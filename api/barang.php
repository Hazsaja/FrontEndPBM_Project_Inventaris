<?php
declare(strict_types=1);

/**
 * CRUD Data Barang / Alat Lab.
 * Sumber data: simlab.db (tabel items, categories, locations, laboratorium).
 * Semua query memakai prepared statement PDO.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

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
        'gambar'        => (string) ($row['gambar'] ?? ''),
        'created_at'    => $row['created_at'] ?? null,
        'updated_at'    => $row['updated_at'] ?? null,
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
    ];
}

try {
    handle_options();
    $pdo = Database::connect();
    $method = api_method();
    // Semua endpoint barang hanya untuk pengguna yang sudah login.
    require_auth($pdo);

    // Metadata untuk dropdown form barang (kategori, lokasi, laboratorium).
    if ($method === 'GET' && ($_GET['action'] ?? '') === 'meta') {
        $stmt = $pdo->prepare('SELECT id, nama FROM categories ORDER BY nama');
        $stmt->execute();
        $kategori = array_map(
            static fn(array $r): array => ['id' => (int) $r['id'], 'nama' => (string) $r['nama']],
            $stmt->fetchAll()
        );

        $stmt = $pdo->prepare('SELECT id, nama_lokasi AS nama FROM locations ORDER BY nama_lokasi');
        $stmt->execute();
        $lokasi = array_map(
            static fn(array $r): array => ['id' => (int) $r['id'], 'nama' => (string) $r['nama']],
            $stmt->fetchAll()
        );

        $stmt = $pdo->prepare('SELECT id, nama_lab AS nama FROM laboratorium ORDER BY nama_lab');
        $stmt->execute();
        $lab = array_map(
            static fn(array $r): array => ['id' => (int) $r['id'], 'nama' => (string) $r['nama']],
            $stmt->fetchAll()
        );

        json_success([
            'kategori' => $kategori,
            'lokasi'   => $lokasi,
            'lab'      => $lab,
        ]);
    }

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
                     stok, satuan, kondisi, stok_minimum, deskripsi)
                 VALUES
                    (:kode_barang, :nama_barang, :id_kategori, :id_lokasi, :id_lab,
                     :stok, :satuan, :kondisi, :stok_minimum, :deskripsi)'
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
                    deskripsi    = :deskripsi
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
