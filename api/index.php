<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

try {
    $pdo = Database::connect();

    $stmt = $pdo->query("SELECT COUNT(*) FROM barang");
    $jumlahBarang = (int) $stmt->fetchColumn();

    json_success([
        'app'    => 'Inventaris Lab API',
        'modul'  => 'Anggota 1 - Data Barang / Alat Lab',
        'db'     => 'inventaris_lab_pbm',
        'status' => 'koneksi database berhasil',
        'barang' => $jumlahBarang,
        'endpoints' => [
            'GET    /api/barang.php'         => 'Daftar barang (filter: kategori_id, lokasi_id, q)',
            'GET    /api/barang.php?id=1'    => 'Detail barang + ketersediaan stok',
            'POST   /api/barang.php'         => 'Tambah barang',
            'PUT    /api/barang.php?id=1'    => 'Ubah barang',
            'DELETE /api/barang.php?id=1'    => 'Hapus barang',
        ],
    ]);
} catch (Throwable $e) {
    json_error('Koneksi database gagal: ' . $e->getMessage(), 500);
}
