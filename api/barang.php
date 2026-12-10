<?php
declare(strict_types=1);

/**
 * CRUD Data Barang / Alat Lab — Anggota 1.
 * Semua query memakai prepared statement PDO.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

function normalize_barang(array $row): array
{
    $kondisi = (string) $row['kondisi'];
    return [
        'id'            => (int) $row['id'],
        'kode_barang'   => (string) $row['kode_barang'],
        'nama_barang'   => (string) $row['nama_barang'],
        'kategori_id'   => (int) $row['kategori_id'],
        'nama_kategori' => (string) ($row['nama_kategori'] ?? ''),
        'lokasi_id'     => (int) $row['lokasi_id'],
        'nama_lokasi'   => (string) ($row['nama_lokasi'] ?? ''),
        'stok'          => (int) $row['stok'],
        'satuan'        => (string) $row['satuan'],
        'kondisi'       => $kondisi,
        'kondisi_label' => $kondisi === 'rusak' ? 'Rusak' : 'Bagus',
        'stok_minimum'  => (int) $row['stok_minimum'],
        'keterangan'    => (string) ($row['keterangan'] ?? ''),
        'created_at'    => $row['created_at'] ?? null,
        'updated_at'    => $row['updated_at'] ?? null,
    ];
}

function get_barang_row(PDO $pdo, int $id): ?array
{
    $stmt = $pdo->prepare(
        'SELECT b.*, k.nama_kategori, l.nama_lokasi
         FROM barang b
         JOIN kategori k ON k.id = b.kategori_id
         JOIN lokasi l ON l.id = b.lokasi_id
         WHERE b.id = :id'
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
    ensure_exists($pdo, 'kategori', $kategoriId, 'Kategori');
    ensure_exists($pdo, 'lokasi', $lokasiId, 'Lokasi');

    $stok   = int_field('stok', false, 0, 0);
    $satuan = str_field('satuan', 20, false, 'unit');
    if ($satuan === '') {
        $satuan = 'unit';
    }

    $kondisi = strtolower(str_field('kondisi', 10, false, 'bagus'));
    if (!in_array($kondisi, ['bagus', 'rusak'], true)) {
        json_error('Kondisi harus bagus atau rusak.', 422);
    }

    $minimum   = int_field('stok_minimum', false, 1, 0);
    $keterangan = str_field('keterangan', 5000, false, '');

    // Cegah duplikat kode barang.
    if ($id === null) {
        $stmt = $pdo->prepare('SELECT id FROM barang WHERE kode_barang = :kode');
        $stmt->execute(['kode' => $kode]);
    } else {
        $stmt = $pdo->prepare('SELECT id FROM barang WHERE kode_barang = :kode AND id <> :id');
        $stmt->execute(['kode' => $kode, 'id' => $id]);
    }
    if ($stmt->fetch() !== false) {
        json_error('Kode barang "' . $kode . '" sudah digunakan.', 409);
    }

    return [
        'kode_barang'  => $kode,
        'nama_barang'  => $nama,
        'kategori_id'  => $kategoriId,
        'lokasi_id'    => $lokasiId,
        'stok'         => $stok,
        'satuan'       => $satuan,
        'kondisi'      => $kondisi,
        'stok_minimum' => $minimum,
        'keterangan'   => $keterangan,
    ];
}

try {
    $pdo = Database::connect();
    $method = api_method();

    if ($method === 'OPTIONS') {
        http_response_code(204);
        exit;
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
                        COALESCE(SUM(CASE WHEN p.status IN ('menunggu','disetujui') THEN dp.jumlah ELSE 0 END), 0) AS dipesan,
                        COALESCE(SUM(CASE WHEN p.status = 'sedang_dipinjam' THEN dp.jumlah ELSE 0 END), 0) AS dipinjam,
                        COALESCE(SUM(CASE WHEN p.status = 'selesai' THEN dp.jumlah ELSE 0 END), 0) AS selesai
                     FROM detail_permintaan dp
                     JOIN permintaan p ON p.id = dp.permintaan_id
                     WHERE dp.barang_id = :id"
                );
                $stmt->execute(['id' => $id]);
                $ringkasan = $stmt->fetch() ?: ['dipesan' => 0, 'dipinjam' => 0, 'selesai' => 0];

                $dipesan = (int) $ringkasan['dipesan'];
                $dipinjam = (int) $ringkasan['dipinjam'];
                $stok = $barang['stok'];
                $minimum = $barang['stok_minimum'];

                $barang['dipesan'] = $dipesan;
                $barang['dipinjam'] = $dipinjam;
                $barang['selesai'] = (int) $ringkasan['selesai'];
                $barang['tersedia'] = max(0, $stok - $dipesan);
                $barang['status_stok'] = $stok <= 0
                    ? 'Habis'
                    : ($stok <= $minimum ? 'Stok Minimum' : 'Aman');

                json_success($barang);
            }

            // Daftar barang + filter kategori, lokasi, kata kunci.
            $where = [];
            $params = [];

            if (isset($_GET['kategori_id']) && $_GET['kategori_id'] !== '') {
                $where[] = 'b.kategori_id = :kategori_id';
                $params['kategori_id'] = (int) $_GET['kategori_id'];
            }
            if (isset($_GET['lokasi_id']) && $_GET['lokasi_id'] !== '') {
                $where[] = 'b.lokasi_id = :lokasi_id';
                $params['lokasi_id'] = (int) $_GET['lokasi_id'];
            }
            $q = trim((string) ($_GET['q'] ?? ''));
            if ($q !== '') {
                $where[] = '(b.nama_barang LIKE :q1 OR b.kode_barang LIKE :q2)';
                $params['q1'] = '%' . $q . '%';
                $params['q2'] = '%' . $q . '%';
            }

            $sql = 'SELECT b.*, k.nama_kategori, l.nama_lokasi
                    FROM barang b
                    JOIN kategori k ON k.id = b.kategori_id
                    JOIN lokasi l ON l.id = b.lokasi_id';
            if ($where !== []) {
                $sql .= ' WHERE ' . implode(' AND ', $where);
            }
            $sql .= ' ORDER BY b.id DESC';

            $stmt = $pdo->prepare($sql);
            $stmt->execute($params);
            $rows = $stmt->fetchAll();
            json_success(array_map('normalize_barang', $rows));

        case 'POST':
            $data = collect_barang_input($pdo);

            $stmt = $pdo->prepare(
                'INSERT INTO barang
                    (kode_barang, nama_barang, kategori_id, lokasi_id, stok, satuan, kondisi, stok_minimum, keterangan)
                 VALUES
                    (:kode_barang, :nama_barang, :kategori_id, :lokasi_id, :stok, :satuan, :kondisi, :stok_minimum, :keterangan)'
            );
            $stmt->execute($data);
            $id = (int) $pdo->lastInsertId();

            json_success(get_barang_row($pdo, $id), 201, 'Barang berhasil ditambahkan.');

        case 'PUT':
        case 'PATCH':
            $id = request_id();
            ensure_exists($pdo, 'barang', $id, 'Barang');
            $data = collect_barang_input($pdo, $id);
            $data['id'] = $id;

            $stmt = $pdo->prepare(
                'UPDATE barang SET
                    kode_barang  = :kode_barang,
                    nama_barang  = :nama_barang,
                    kategori_id  = :kategori_id,
                    lokasi_id    = :lokasi_id,
                    stok         = :stok,
                    satuan       = :satuan,
                    kondisi      = :kondisi,
                    stok_minimum = :stok_minimum,
                    keterangan   = :keterangan
                 WHERE id = :id'
            );
            $stmt->execute($data);

            json_success(get_barang_row($pdo, $id), 200, 'Barang berhasil diperbarui.');

        case 'DELETE':
            $id = request_id();
            ensure_exists($pdo, 'barang', $id, 'Barang');

            $stmt = $pdo->prepare('SELECT COUNT(*) FROM detail_permintaan WHERE barang_id = :id');
            $stmt->execute(['id' => $id]);
            if ((int) $stmt->fetchColumn() > 0) {
                json_error('Barang tidak dapat dihapus karena masih digunakan dalam permintaan.', 409);
            }

            $stmt = $pdo->prepare('DELETE FROM barang WHERE id = :id');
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
