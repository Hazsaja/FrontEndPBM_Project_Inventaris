<?php
declare(strict_types=1);

/**
 * Koneksi database memakai PDO dengan driver pdo_sqlite.
 *
 * Sumber data utama aplikasi adalah `api/data/simlab.db` (salinan dari
 * simlab.db). Lokasi file bisa dioverride lewat environment variable DB_PATH,
 * misalnya saat deploy ke server lain.
 */
final class Database
{
    private static ?PDO $pdo = null;

    public static function connect(): PDO
    {
        if (self::$pdo === null) {
            $path = getenv('DB_PATH');
            if ($path === false || $path === '') {
                $path = __DIR__ . '/../data/simlab.db';
            }

            if (!is_file($path)) {
                throw new RuntimeException('File database tidak ditemukan: ' . $path);
            }

            self::$pdo = new PDO('sqlite:' . $path, null, null, [
                PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            ]);

            // SQLite mematikan foreign key secara default.
            self::$pdo->exec('PRAGMA foreign_keys = ON');
            self::$pdo->exec('PRAGMA busy_timeout = 5000');
        }

        return self::$pdo;
    }
}
