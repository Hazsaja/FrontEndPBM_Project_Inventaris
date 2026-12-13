<?php
declare(strict_types=1);

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

try {
    $pdo = Database::connect();

    $stmt = $pdo->query('SELECT COUNT(*) FROM items');
    $jumlahBarang = (int) $stmt->fetchColumn();

    json_success([
        'app'    => 'Inventaris Lab API',
        'db'     => 'simlab.db (SQLite)',
        'status' => 'koneksi database berhasil',
        'barang' => $jumlahBarang,
        'catatan' => 'Selain login, semua endpoint data membutuhkan header Authorization: Bearer <token>.',
        'endpoints' => [
            'POST   /api/auth.php?action=login'            => 'Login, mengembalikan user + token',
            'GET    /api/auth.php?action=me'               => 'Data user dari token',
            'POST   /api/auth.php?action=logout'           => 'Hapus token aktif',
            'POST   /api/auth.php?action=update-profile'   => 'Ubah profil sendiri',
            'POST   /api/auth.php?action=change-password'  => 'Ubah password sendiri',
            'GET    /api/users.php'                        => 'Daftar user (admin)',
            'POST   /api/users.php'                        => 'Tambah user (admin)',
            'PUT    /api/users.php?id=1'                   => 'Ubah user (admin)',
            'PATCH  /api/users.php?action=reset-password&id=1' => 'Reset password user (admin)',
            'DELETE /api/users.php?id=1'                   => 'Hapus user (admin)',
            'GET    /api/barang.php'                       => 'Daftar barang (filter: kategori_id, lokasi_id, lab_id, kondisi, q)',
            'GET    /api/barang.php?id=1'                  => 'Detail barang + ketersediaan stok',
            'POST   /api/barang.php'                       => 'Tambah barang (opsional: gambar_data base64 + gambar_nama)',
            'PUT    /api/barang.php?id=1'                  => 'Ubah barang',
            'DELETE /api/barang.php?id=1'                  => 'Hapus barang',
            'GET    /api/lokasi.php'                       => 'Master lokasi dari tabel locations',
            'GET    /api/lab.php'                          => 'Master laboratorium dari tabel laboratorium',
        ],
    ]);
} catch (Throwable $e) {
    json_error('Koneksi database gagal: ' . $e->getMessage(), 500);
}
