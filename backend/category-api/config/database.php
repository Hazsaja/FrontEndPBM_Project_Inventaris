<?php
declare(strict_types=1);

function categoryDatabase(): PDO
{
    $configuredPath = getenv('CATEGORY_SQLITE_PATH');
    $databasePath = $configuredPath !== false && $configuredPath !== ''
        ? $configuredPath
        : dirname(__DIR__) . '/storage/categories.sqlite';

    $directory = dirname($databasePath);
    if (!is_dir($directory) && !mkdir($directory, 0775, true) && !is_dir($directory)) {
        throw new RuntimeException('Direktori database kategori tidak dapat dibuat.');
    }

    $pdo = new PDO('sqlite:' . $databasePath, null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);
    $pdo->exec('PRAGMA foreign_keys = ON');
    $pdo->exec('PRAGMA busy_timeout = 5000');

    $tableExists = $pdo->query(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'kategori'"
    )->fetchColumn() !== false;
    $pdo->exec(
        'CREATE TABLE IF NOT EXISTS kategori (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nama_kategori TEXT NOT NULL COLLATE NOCASE UNIQUE,
            deskripsi TEXT,
            created_at TEXT NOT NULL DEFAULT (datetime(\'now\'))
        )'
    );

    if (!$tableExists) {
        // Seed only when creating a brand-new backend database. Never seed on
        // every request: doing so would recreate categories users deleted.
        $seed = $pdo->prepare(
            'INSERT INTO kategori (id, nama_kategori, deskripsi, created_at)
             VALUES (:id, :nama, :deskripsi, :created_at)'
        );
        $initialCategories = [
            [1, 'IoT (Internet of Things)', 'Perangkat dan komponen untuk proyek IoT'],
            [2, 'Jaringan/Networking', 'Kabel, switch, router, dan perangkat jaringan'],
            [3, 'Hardware/Elektronik', 'Komponen elektronik umum: resistor, kapasitor, IC, dsb.'],
            [4, 'Robotika', 'Kit robot, motor servo, sensor, dan aktuator'],
            [5, 'ATK Lab', 'Alat tulis dan perlengkapan administrasi laboratorium'],
        ];
        foreach ($initialCategories as [$id, $nama, $deskripsi]) {
            $seed->execute([
                ':id' => $id,
                ':nama' => $nama,
                ':deskripsi' => $deskripsi,
                ':created_at' => '2026-05-25 11:43:59',
            ]);
        }
    }

    return $pdo;
}
