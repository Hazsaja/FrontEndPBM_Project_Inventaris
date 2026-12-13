<?php
declare(strict_types=1);

require_once dirname(__DIR__, 3) . DIRECTORY_SEPARATOR . 'api'
    . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . 'database.php';

function categoryDatabase(): PDO
{
    $pdo = Database::connect();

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
