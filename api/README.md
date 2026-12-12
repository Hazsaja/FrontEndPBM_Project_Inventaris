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

## 6. Data barang

Endpoint tetap memakai kontrak JSON lama, tetapi tabelnya sudah dipetakan ke
skema `simlab.db`:

| Field API | Kolom database |
|---|---|
| `kategori_id` | `items.id_kategori` |
| `lokasi_id` | `items.id_lokasi` |
| `keterangan` | `items.deskripsi` |
| `lab_id` | `items.id_lab` |

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/barang.php` | Daftar barang (filter `kategori_id`, `lokasi_id`, `lab_id`, `q`) |
| GET | `/api/barang.php?id=1` | Detail + ketersediaan stok |
| POST | `/api/barang.php` | Tambah barang |
| PUT | `/api/barang.php?id=1` | Ubah barang |
| DELETE | `/api/barang.php?id=1` | Hapus barang |

Kondisi yang diterima: `baik`, `rusak ringan`, `rusak berat`. Nilai lama
`bagus` dan `rusak` masih diterima sebagai alias.

Perhitungan ketersediaan memakai tabel `peminjaman`:

- `dipesan`: status `pending`
- `dipinjam`: status `disetujui`
- `selesai`: status `dikembalikan`
- `tersedia`: `stok - dipesan - dipinjam`

## 7. Aturan bisnis

- Email dan NPM/NIDN unik (HTTP 409).
- User yang masih punya riwayat peminjaman tidak bisa dihapus.
- Admin tidak bisa menghapus akunnya sendiri.
- Reset password mencabut semua token user tersebut.
- Ganti password mencabut token user di perangkat lain.
- Semua query memakai prepared statement PDO.
- Password tidak pernah dikembalikan di respons API.
