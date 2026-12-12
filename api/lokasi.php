<?php
declare(strict_types=1);

/**
 * Data master Lokasi dari database pusat (simlab.db, tabel locations).
 *
 * Endpoint ini dipakai form Barang agar ID lokasi yang dikirim ke barang.php
 * benar-benar mengacu ke tabel `locations`, bukan ke tabel `lokasi` di
 * database lokal Flutter yang berbeda isi dan ID-nya.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

try {
    handle_options();
    $pdo = Database::connect();
    require_auth($pdo);

    if (api_method() !== 'GET') {
        json_error('Metode ' . api_method() . ' tidak didukung.', 405);
    }

    $rows = $pdo->query(
        'SELECT id, nama_lokasi, keterangan FROM locations ORDER BY nama_lokasi ASC'
    )->fetchAll();

    json_success(array_map(static function (array $row): array {
        return [
            'id'          => (int) $row['id'],
            'nama_lokasi' => (string) $row['nama_lokasi'],
            'keterangan'  => (string) ($row['keterangan'] ?? ''),
        ];
    }, $rows));
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
