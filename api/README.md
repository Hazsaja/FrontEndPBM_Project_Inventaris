# API Data Barang / Alat Lab — Anggota 1

Backend PHP + PDO untuk modul Data Barang. **Tidak mengubah kode Flutter**; API ini berjalan terpisah di XAMPP.

## 1. Teknologi
- PHP 8.5.2
- **PDO (PHP Data Objects)** + driver `pdo_mysql` (ekstensi bawaan PHP, tanpa Composer)
- MariaDB 10.4.28 (XAMPP)
- Apache XAMPP
- Format data: JSON

## 2. Menyiapkan database
Database `inventaris_lab` yang sudah ada di XAMPP **tidak dipakai** (skemanya berbeda). Buat database baru:

```bash
/Applications/XAMPP/xamppfiles/bin/mysql -u root \
  -e "CREATE DATABASE IF NOT EXISTS inventaris_lab_pbm CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

/Applications/XAMPP/xamppfiles/bin/mysql -u root inventaris_lab_pbm \
  < lib/data/inventaris_lab.sql
```

Isi: 6 tabel (`kategori`, `lokasi`, `users`, `barang`, `permintaan`, `detail_permintaan`) + 2 view. Seed awal: 5 kategori, 5 lokasi, 1 user admin.

Kredensial default bisa diubah lewat environment variable `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASS`.

## 3. Mengakses API
Pastikan Apache XAMPP berjalan, lalu buka:

```
http://localhost/FrontEndPBM_Project_Inventaris/api/index.php
http://localhost/FrontEndPBM_Project_Inventaris/api/barang.php
```

## 4. Endpoint `barang.php`

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/barang.php` | Daftar barang |
| GET | `/api/barang.php?kategori_id=3&lokasi_id=4&q=esp` | Filter kategori, lokasi, dan kata kunci |
| GET | `/api/barang.php?id=1` | Detail + info ketersediaan stok |
| POST | `/api/barang.php` | Tambah barang |
| PUT | `/api/barang.php?id=1` | Ubah barang |
| DELETE | `/api/barang.php?id=1` | Hapus barang |

### Field
| Field | Tipe | Wajib | Keterangan |
|---|---|---|---|
| `kode_barang` | string(30) | ya | Unik |
| `nama_barang` | string(150) | ya | |
| `kategori_id` | int | ya | FK ke `kategori` |
| `lokasi_id` | int | ya | FK ke `lokasi` |
| `stok` | int ≥ 0 | tidak | Default 0 |
| `satuan` | string(20) | tidak | Default `unit` |
| `kondisi` | `bagus` / `rusak` | tidak | Default `bagus` |
| `stok_minimum` | int ≥ 0 | tidak | Default 1 |
| `keterangan` | text | tidak | |

### Contoh request
```bash
# Tambah
curl -X POST http://localhost/FrontEndPBM_Project_Inventaris/api/barang.php \
  -H 'Content-Type: application/json' \
  -d '{"kode_barang":"BRG-008","nama_barang":"Arduino Nano","kategori_id":3,"lokasi_id":4,"stok":10,"satuan":"unit","kondisi":"bagus","stok_minimum":2,"keterangan":"Alat praktikum"}'

# Ubah
curl -X PUT http://localhost/FrontEndPBM_Project_Inventaris/api/barang.php?id=1 \
  -H 'Content-Type: application/json' \
  -d '{"kode_barang":"BRG-001","nama_barang":"Arduino Uno R3","kategori_id":3,"lokasi_id":4,"stok":18,"satuan":"unit","kondisi":"bagus","stok_minimum":3,"keterangan":"Diperbarui"}'

# Detail
curl http://localhost/FrontEndPBM_Project_Inventaris/api/barang.php?id=1

# Hapus
curl -X DELETE http://localhost/FrontEndPBM_Project_Inventaris/api/barang.php?id=1
```

## 5. Ketersediaan stok
Endpoint detail mengembalikan:
- `stok`: stok fisik di tabel `barang` (sudah dikurangi trigger saat status `sedang_dipinjam`, dan ditambah kembali saat `selesai`)
- `dipesan`: jumlah barang pada permintaan berstatus `menunggu` / `disetujui`
- `dipinjam`: jumlah barang pada permintaan berstatus `sedang_dipinjam`
- `tersedia`: `max(0, stok - dipesan)`
- `status_stok`: `Habis` / `Stok Minimum` / `Aman` berdasarkan `stok_minimum`

## 6. Aturan bisnis
- Kode barang tidak boleh duplikat (HTTP 409).
- `kategori_id` dan `lokasi_id` harus ada di tabel master (HTTP 404).
- Barang yang masih dipakai di `detail_permintaan` tidak bisa dihapus (HTTP 409).
- Semua query memakai **prepared statement PDO**.
