<?php
declare(strict_types=1);

/**
 * Data master Laboratorium dari database pusat (simlab.db, tabel laboratorium).
 * Dipakai form Barang supaya lab_id yang dikirim valid di tabel `items`.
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
        'SELECT id, nama_lab, lokasi, deskripsi FROM laboratorium ORDER BY nama_lab ASC'
    )->fetchAll();

    json_success(array_map(static function (array $row): array {
        return [
            'id'       => (int) $row['id'],
            'nama_lab' => (string) $row['nama_lab'],
            'lokasi'   => (string) ($row['lokasi'] ?? ''),
        ];
    }, $rows));
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
