<?php
declare(strict_types=1);

/**
 * Koneksi database memakai PDO (PHP Data Objects) dengan driver pdo_mysql.
 *
 * PDO adalah ekstensi bawaan PHP, bukan library Composer. Class ini menjadi
 * "library" lokal yang membungkus koneksi agar bisa dipakai semua endpoint.
 */
final class Database
{
    private static ?PDO $pdo = null;

    public static function connect(): PDO
    {
        if (self::$pdo === null) {
            $host = getenv('DB_HOST') ?: '127.0.0.1';
            $name = getenv('DB_NAME') ?: 'inventaris_lab_pbm';
            $user = getenv('DB_USER') ?: 'root';
            $pass = getenv('DB_PASS');
            $pass = $pass === false ? '' : $pass;

            $dsn = "mysql:host={$host};dbname={$name};charset=utf8mb4";

            self::$pdo = new PDO($dsn, $user, $pass, [
                PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
                PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
                PDO::ATTR_EMULATE_PREPARES   => false,
            ]);
        }

        return self::$pdo;
    }
}
