<?php
declare(strict_types=1);

/**
 * CRUD Data Barang / Alat Lab.
 * Sumber data: simlab.db (tabel items, categories, locations, laboratorium).
 * Semua query memakai prepared statement PDO.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

/** URL publik untuk file gambar yang disimpan di folder api/uploads. */
function gambar_url(?string $nama): ?string
{
    if ($nama === null || $nama === '') {
        return null;
    }
    if (preg_match('#^https?://#i', $nama) === 1) {
        return $nama;
    }

    $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (strtolower((string) ($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '')) === 'https');
    $host = (string) ($_SERVER['HTTP_HOST'] ?? 'localhost:8000');
    $dir = rtrim(str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/api/barang.php')), '/');

    return ($https ? 'https' : 'http') . '://' . $host . $dir . '/uploads/' . rawurlencode($nama);
}

/**
 * Simpan gambar dari base64 ke api/uploads dan kembalikan nama filenya.
 * Mengembalikan '' bila tidak ada gambar baru dikirim.
 */
function simpan_gambar_barang(mixed $data, mixed $namaAsli): string
{
    if ($data === null || $data === '' || !is_string($data)) {
        return '';
    }

    $bin = base64_decode($data, true);
    if ($bin === false || $bin === '') {
        json_error('Data gambar tidak valid.', 422);
    }
    if (strlen($bin) > 2 * 1024 * 1024) {
        json_error('Ukuran gambar maksimal 2 MB.', 422);
    }

    $nama = is_string($namaAsli)
        ? basename(str_replace('\\', '/', $namaAsli))
        : 'gambar';
    $nama = preg_replace('/[^A-Za-z0-9._-]/', '_', $nama) ?: 'gambar';
    $ekstensi = strtolower(pathinfo($nama, PATHINFO_EXTENSION));
    $diizinkan = ['png' => 'image/png', 'jpg' => 'image/jpeg', 'jpeg' => 'image/jpeg', 'webp' => 'image/webp'];

    if (function_exists('finfo_open')) {
        $finfo = finfo_open(FILEINFO_MIME_TYPE);
        $mime = $finfo === false ? '' : (string) finfo_buffer($finfo, $bin);
        // finfo_close() deprecated sejak PHP 8.5; objek dibebaskan otomatis.
        if ($mime !== '' && !in_array($mime, $diizinkan, true)) {
            json_error('Format gambar harus PNG, JPG, atau WEBP.', 422);
        }
        if ($mime === '' && !isset($diizinkan[$ekstensi])) {
            json_error('Format gambar harus PNG, JPG, atau WEBP.', 422);
        }
    } elseif (!isset($diizinkan[$ekstensi])) {
        json_error('Format gambar harus PNG, JPG, atau WEBP.', 422);
    }

    if ($nama === '' || $nama === '.' || $nama === '..') {
        $nama = 'gambar.' . ($ekstensi !== '' ? $ekstensi : 'png');
    }

    $namaFile = date('YmdHis') . '_' . random_int(100, 999) . '_' . $nama;
    $folder = __DIR__ . '/uploads';
    if (!is_dir($folder) && !mkdir($folder, 0755, true) && !is_dir($folder)) {
        json_error('Gagal menyiapkan folder upload.', 500);
    }
    if (file_put_contents($folder . DIRECTORY_SEPARATOR . $namaFile, $bin, LOCK_EX) === false) {
        json_error('Gagal menyimpan gambar.', 500);
    }

    return $namaFile;
}

function normalize_barang(array $row): array
{
    $kondisi = (string) $row['kondisi'];
    $label = match ($kondisi) {
        'baik'         => 'Baik',
        'rusak ringan' => 'Rusak Ringan',
        'rusak berat'  => 'Rusak Berat',
        default        => ucfirst($kondisi),
    };

    return [
        'id'            => (int) $row['id'],
        'kode_barang'   => (string) $row['kode_barang'],
        'nama_barang'   => (string) $row['nama_barang'],
        'kategori_id'   => (int) ($row['id_kategori'] ?? 0),
        'nama_kategori' => (string) ($row['nama_kategori'] ?? ''),
        'lokasi_id'     => (int) ($row['id_lokasi'] ?? 0),
        'nama_lokasi'   => (string) ($row['nama_lokasi'] ?? ''),
        'lab_id'        => $row['id_lab'] === null ? null : (int) $row['id_lab'],
        'nama_lab'      => (string) ($row['nama_lab'] ?? ''),
        'stok'          => (int) $row['stok'],
        'satuan'        => (string) ($row['satuan'] ?? 'unit'),
        'kondisi'       => $kondisi,
        'kondisi_label' => $label,
        'stok_minimum'  => (int) ($row['stok_minimum'] ?? 1),
        'keterangan'    => (string) ($row['deskripsi'] ?? ''),
        'created_at'    => $row['created_at'] ?? null,
        'updated_at'    => $row['updated_at'] ?? null,
        'gambar'        => (string) ($row['gambar'] ?? ''),
        'gambar_url'    => gambar_url($row['gambar'] ?? null),
    ];
}

function get_barang_row(PDO $pdo, int $id): ?array
{
    $stmt = $pdo->prepare(
        'SELECT i.*, c.nama AS nama_kategori, l.nama_lokasi, lab.nama_lab
         FROM items i
         LEFT JOIN categories c ON c.id = i.id_kategori
         LEFT JOIN locations l ON l.id = i.id_lokasi
         LEFT JOIN laboratorium lab ON lab.id = i.id_lab
         WHERE i.id = :id'
    );
    $stmt->execute(['id' => $id]);
    $row = $stmt->fetch();
    return $row === false ? null : normalize_barang($row);
}

/** Validasi & kumpulkan field dari request untuk POST/PUT. */
function collect_barang_input(PDO $pdo, ?int $id = null): array
{
    $kode = str_field('kode_barang', 30, true);
    $nama = str_field('nama_barang', 150, true);

    $kategoriId = int_field('kategori_id', true, 0, 1);
    $lokasiId   = int_field('lokasi_id', true, 0, 1);
    ensure_exists($pdo, 'categories', $kategoriId, 'Kategori');
    ensure_exists($pdo, 'locations', $lokasiId, 'Lokasi');

    $labId = int_field('lab_id', false, 0, 0);
    if ($labId > 0) {
        ensure_exists($pdo, 'laboratorium', $labId, 'Laboratorium');
    }

    $stok   = int_field('stok', false, 0, 0);
    $satuan = str_field('satuan', 20, false, 'unit');
    if ($satuan === '') {
        $satuan = 'unit';
    }

    $kondisi = strtolower(str_field('kondisi', 20, false, 'baik'));
    // Terima nilai lama (bagus/rusak) agar klien lama tetap jalan.
    $kondisi = match ($kondisi) {
        'bagus' => 'baik',
        'rusak' => 'rusak ringan',
        default => $kondisi,
    };
    if (!in_array($kondisi, ['baik', 'rusak ringan', 'rusak berat'], true)) {
        json_error('Kondisi harus baik, rusak ringan, atau rusak berat.', 422);
    }

    $minimum    = int_field('stok_minimum', false, 1, 0);
    $keterangan = str_field('keterangan', 5000, false, '');

    // Gambar: nama file lama dipertahankan bila tidak ada upload baru.
    $gambar = '';
    if ($id !== null) {
        $stmtGambar = $pdo->prepare('SELECT gambar FROM items WHERE id = :id');
        $stmtGambar->execute(['id' => $id]);
        $gambar = (string) ($stmtGambar->fetchColumn() ?: '');
    }
    $gambarBody = body_value('gambar', null);
    if ($gambarBody !== null && is_scalar($gambarBody)) {
        $gambar = trim((string) $gambarBody);
        $panjang = function_exists('mb_strlen') ? mb_strlen($gambar, 'UTF-8') : strlen($gambar);
        if ($panjang > 255) {
            json_error('Field gambar maksimal 255 karakter.', 422);
        }
    }
    $gambarBaru = simpan_gambar_barang(
        body_value('gambar_data', null),
        body_value('gambar_nama', null)
    );
    if ($gambarBaru !== '') {
        $gambar = $gambarBaru;
    }

    // Cegah duplikat kode barang.
    if ($id === null) {
        $stmt = $pdo->prepare('SELECT id FROM items WHERE kode_barang = :kode');
        $stmt->execute(['kode' => $kode]);
    } else {
        $stmt = $pdo->prepare('SELECT id FROM items WHERE kode_barang = :kode AND id <> :id');
        $stmt->execute(['kode' => $kode, 'id' => $id]);
    }
    if ($stmt->fetch() !== false) {
        json_error('Kode barang "' . $kode . '" sudah digunakan.', 409);
    }

    return [
        'kode_barang'  => $kode,
        'nama_barang'  => $nama,
        'id_kategori'  => $kategoriId,
        'id_lokasi'    => $lokasiId,
        'id_lab'       => $labId > 0 ? $labId : null,
        'stok'         => $stok,
        'satuan'       => $satuan,
        'kondisi'      => $kondisi,
        'stok_minimum' => $minimum,
        'deskripsi'    => $keterangan,
        'gambar'       => $gambar,
    ];
}

try {
    handle_options();
    $pdo = Database::connect();
    $method = api_method();
    // Semua endpoint barang hanya untuk pengguna yang sudah login.
    require_auth($pdo);

    switch ($method) {
        case 'GET':
            // Detail barang beserta ketersediaan stok.
            if (isset($_GET['id'])) {
                $id = request_id();
                $barang = get_barang_row($pdo, $id);
                if ($barang === null) {
                    json_error('Barang tidak ditemukan.', 404);
                }

                $stmt = $pdo->prepare(
                    "SELECT
                        COALESCE(SUM(CASE WHEN status = 'pending' THEN jumlah ELSE 0 END), 0) AS dipesan,
                        COALESCE(SUM(CASE WHEN status = 'disetujui' THEN jumlah ELSE 0 END), 0) AS dipinjam,
                        COALESCE(SUM(CASE WHEN status = 'dikembalikan' THEN jumlah ELSE 0 END), 0) AS selesai
                     FROM peminjaman
                     WHERE item_id = :id"
                );
                $stmt->execute(['id' => $id]);
                $ringkasan = $stmt->fetch() ?: ['dipesan' => 0, 'dipinjam' => 0, 'selesai' => 0];

                $dipesan = (int) $ringkasan['dipesan'];
                $dipinjam = (int) $ringkasan['dipinjam'];
                $tersedia = max(0, $barang['stok'] - $dipesan - $dipinjam);
                $minimum = $barang['stok_minimum'];

                $barang['dipesan'] = $dipesan;
                $barang['dipinjam'] = $dipinjam;
                $barang['selesai'] = (int) $ringkasan['selesai'];
                $barang['tersedia'] = $tersedia;
                $barang['status_stok'] = $tersedia <= 0
                    ? 'Habis'
                    : ($tersedia <= $minimum ? 'Stok Minimum' : 'Aman');

                json_success($barang);
            }

            // Daftar barang + filter kategori, lokasi, kata kunci.
            $where = [];
            $params = [];

            if (isset($_GET['kategori_id']) && $_GET['kategori_id'] !== '') {
                $where[] = 'i.id_kategori = :kategori_id';
                $params['kategori_id'] = (int) $_GET['kategori_id'];
            }
            if (isset($_GET['lokasi_id']) && $_GET['lokasi_id'] !== '') {
                $where[] = 'i.id_lokasi = :lokasi_id';
                $params['lokasi_id'] = (int) $_GET['lokasi_id'];
            }
            if (isset($_GET['lab_id']) && $_GET['lab_id'] !== '') {
                $where[] = 'i.id_lab = :lab_id';
                $params['lab_id'] = (int) $_GET['lab_id'];
            }
            if (isset($_GET['kondisi']) && $_GET['kondisi'] !== '') {
                $kondisiFilter = strtolower(trim((string) $_GET['kondisi']));
                $kondisiFilter = match ($kondisiFilter) {
                    'bagus' => 'baik',
                    'rusak' => 'rusak ringan',
                    default => $kondisiFilter,
                };
                if (!in_array($kondisiFilter, ['baik', 'rusak ringan', 'rusak berat'], true)) {
                    json_error('Filter kondisi tidak dikenal.', 422);
                }
                $where[] = 'i.kondisi = :kondisi';
                $params['kondisi'] = $kondisiFilter;
            }
            $q = trim((string) ($_GET['q'] ?? ''));
            if ($q !== '') {
                $where[] = '(i.nama_barang LIKE :q1 OR i.kode_barang LIKE :q2)';
                $params['q1'] = '%' . $q . '%';
                $params['q2'] = '%' . $q . '%';
            }

            $sql = 'SELECT i.*, c.nama AS nama_kategori, l.nama_lokasi, lab.nama_lab
                    FROM items i
                    LEFT JOIN categories c ON c.id = i.id_kategori
                    LEFT JOIN locations l ON l.id = i.id_lokasi
                    LEFT JOIN laboratorium lab ON lab.id = i.id_lab';
            if ($where !== []) {
                $sql .= ' WHERE ' . implode(' AND ', $where);
            }
            $sql .= ' ORDER BY i.id DESC';

            $stmt = $pdo->prepare($sql);
            $stmt->execute($params);
            $rows = $stmt->fetchAll();
            json_success(array_map('normalize_barang', $rows));

        case 'POST':
            $data = collect_barang_input($pdo);

            $stmt = $pdo->prepare(
                'INSERT INTO items
                    (kode_barang, nama_barang, id_kategori, id_lokasi, id_lab,
                     stok, satuan, kondisi, stok_minimum, deskripsi, gambar)
                 VALUES
                    (:kode_barang, :nama_barang, :id_kategori, :id_lokasi, :id_lab,
                     :stok, :satuan, :kondisi, :stok_minimum, :deskripsi, :gambar)'
            );
            $stmt->execute($data);
            $id = (int) $pdo->lastInsertId();

            json_success(get_barang_row($pdo, $id), 201, 'Barang berhasil ditambahkan.');

        case 'PUT':
        case 'PATCH':
            $id = request_id();
            ensure_exists($pdo, 'items', $id, 'Barang');
            $data = collect_barang_input($pdo, $id);
            $data['id'] = $id;

            $stmt = $pdo->prepare(
                'UPDATE items SET
                    kode_barang  = :kode_barang,
                    nama_barang  = :nama_barang,
                    id_kategori  = :id_kategori,
                    id_lokasi    = :id_lokasi,
                    id_lab       = :id_lab,
                    stok         = :stok,
                    satuan       = :satuan,
                    kondisi      = :kondisi,
                    stok_minimum = :stok_minimum,
                    deskripsi    = :deskripsi,
                    gambar       = :gambar
                 WHERE id = :id'
            );
            $stmt->execute($data);

            json_success(get_barang_row($pdo, $id), 200, 'Barang berhasil diperbarui.');

        case 'DELETE':
            $id = request_id();
            ensure_exists($pdo, 'items', $id, 'Barang');

            $stmt = $pdo->prepare('SELECT COUNT(*) FROM peminjaman WHERE item_id = :id');
            $stmt->execute(['id' => $id]);
            if ((int) $stmt->fetchColumn() > 0) {
                json_error('Barang tidak dapat dihapus karena masih digunakan dalam peminjaman.', 409);
            }

            $stmt = $pdo->prepare('DELETE FROM items WHERE id = :id');
            $stmt->execute(['id' => $id]);

            json_success(['id' => $id], 200, 'Barang berhasil dihapus.');

        default:
            json_error('Metode ' . $method . ' tidak didukung.', 405);
    }
} catch (PDOException $e) {
    json_error('Kesalahan database: ' . $e->getMessage(), 500);
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
