<?php
declare(strict_types=1);

function categoryDatabase(): PDO
{
    $configuredPath = getenv('CATEGORY_SQLITE_PATH');
    $databasePath = $configuredPath !== false && $configuredPath !== ''
        ? $configuredPath
        : dirname(__DIR__, 3) . DIRECTORY_SEPARATOR . 'simlab.db';

    if (!is_file($databasePath) || !is_readable($databasePath)) {
        throw new RuntimeException('Database pusat SIMLAB tidak ditemukan atau tidak dapat dibaca.');
    }

    $pdo = new PDO('sqlite:' . $databasePath, null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);
    $pdo->exec('PRAGMA foreign_keys = ON');
    $pdo->exec('PRAGMA busy_timeout = 5000');

    if ((int) $pdo->query('PRAGMA foreign_keys')->fetchColumn() !== 1) {
        throw new RuntimeException('Foreign key SQLite tidak berhasil diaktifkan.');
    }

    $requiredColumns = [
        'categories' => ['id', 'nama', 'deskripsi', 'created_at'],
        'items' => ['id_kategori'],
    ];
    foreach ($requiredColumns as $table => $required) {
        $columns = $pdo->query(
            'PRAGMA table_info(' . $pdo->quote($table) . ')'
        )->fetchAll(PDO::FETCH_COLUMN, 1);
        if (array_diff($required, $columns) !== []) {
            throw new RuntimeException(
                "Struktur database SIMLAB tidak sesuai: tabel $table tidak memiliki kolom yang diperlukan."
            );
        }
    }

    return $pdo;
}
