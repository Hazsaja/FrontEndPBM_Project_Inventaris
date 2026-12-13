<?php
declare(strict_types=1);

/**
 * Data master Kategori dari database pusat (simlab.db, tabel categories).
 *
 * Endpoint ini menggantikan category-api terpisah: ID yang dipakai form Barang
 * harus mengacu ke tabel `categories` yang sama dengan `items.id_kategori`.
 * Semua user yang login boleh membaca; hanya admin/laboran yang boleh mengubah.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

function normalize_kategori(array $row): array
{
    return [
        'id'            => (int) $row['id'],
        'nama_kategori' => (string) $row['nama'],
        'deskripsi'     => (string) ($row['deskripsi'] ?? ''),
        'created_at'    => (string) ($row['created_at'] ?? ''),
    ];
}

function get_kategori_or_404(PDO $pdo, int $id): array
{
    $stmt = $pdo->prepare('SELECT * FROM categories WHERE id = :id LIMIT 1');
    $stmt->execute(['id' => $id]);
    $row = $stmt->fetch();
    if ($row === false) {
        json_error("Kategori dengan id {$id} tidak ditemukan.", 404);
    }
    return $row;
}

function require_staff(array $current): void
{
    if (!in_array($current['role'], ['admin', 'laboran'], true)) {
        json_error('Anda tidak memiliki akses untuk mengubah kategori.', 403);
    }
}

/** Pastikan nama kategori unik (tanpa membedakan huruf besar/kecil). */
function ensure_kategori_unik(PDO $pdo, string $nama, ?int $abaikanId = null): void
{
    $sql = 'SELECT id FROM categories WHERE LOWER(nama) = LOWER(:nama)';
    $params = ['nama' => $nama];
    if ($abaikanId !== null) {
        $sql .= ' AND id <> :id';
        $params['id'] = $abaikanId;
    }
    $stmt = $pdo->prepare($sql . ' LIMIT 1');
    $stmt->execute($params);
    if ($stmt->fetch() !== false) {
        json_error("Kategori \"{$nama}\" sudah terdaftar.", 409);
    }
}

function kategori_input(): array
{
    $nama = str_field('nama_kategori', 100, true);
    $deskripsi = str_field('deskripsi', 255);

    return [$nama, $deskripsi];
}

try {
    handle_options();
    $pdo = Database::connect();
    $current = require_auth($pdo);
    $method = api_method();

    switch ($method) {
        case 'GET':
            if (isset($_GET['id']) && $_GET['id'] !== '') {
                $id = request_id();
                json_success(normalize_kategori(get_kategori_or_404($pdo, $id)));
            }

            $rows = $pdo->query(
                'SELECT * FROM categories ORDER BY nama ASC'
            )->fetchAll();
            json_success(array_map('normalize_kategori', $rows));

        case 'POST':
            require_staff($current);
            [$nama, $deskripsi] = kategori_input();
            ensure_kategori_unik($pdo, $nama);

            $stmt = $pdo->prepare(
                "INSERT INTO categories (nama, deskripsi, created_at)
                 VALUES (:nama, :deskripsi, datetime('now'))"
            );
            $stmt->execute(['nama' => $nama, 'deskripsi' => $deskripsi]);
            $id = (int) $pdo->lastInsertId();

            json_success(
                normalize_kategori(get_kategori_or_404($pdo, $id)),
                201,
                'Kategori berhasil ditambahkan.'
            );

        case 'PUT':
            require_staff($current);
            $id = request_id();
            get_kategori_or_404($pdo, $id);
            [$nama, $deskripsi] = kategori_input();
            ensure_kategori_unik($pdo, $nama, $id);

            $stmt = $pdo->prepare(
                'UPDATE categories SET nama = :nama, deskripsi = :deskripsi
                 WHERE id = :id'
            );
            $stmt->execute([
                'nama'      => $nama,
                'deskripsi' => $deskripsi,
                'id'        => $id,
            ]);

            json_success(
                normalize_kategori(get_kategori_or_404($pdo, $id)),
                200,
                'Kategori berhasil diperbarui.'
            );

        case 'DELETE':
            require_staff($current);
            $id = request_id();
            get_kategori_or_404($pdo, $id);

            $stmt = $pdo->prepare(
                'SELECT COUNT(*) FROM items WHERE id_kategori = :id'
            );
            $stmt->execute(['id' => $id]);
            $dipakai = (int) $stmt->fetchColumn();
            if ($dipakai > 0) {
                json_error(
                    "Kategori tidak dapat dihapus karena masih dipakai {$dipakai} barang.",
                    409
                );
            }

            $stmt = $pdo->prepare('DELETE FROM categories WHERE id = :id');
            $stmt->execute(['id' => $id]);

            json_success(['id' => $id], 200, 'Kategori berhasil dihapus.');

        default:
            json_error('Metode ' . $method . ' tidak didukung.', 405);
    }
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
