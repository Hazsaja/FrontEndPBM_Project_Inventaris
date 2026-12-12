<?php
declare(strict_types=1);

/**
 * Migrasi password plaintext menjadi hash bcrypt.
 *
 * Script ini memindai tabel users lalu mengganti nilai yang belum berupa hash
 * dengan password_hash() dari nilai lamanya. Password yang sudah berupa hash
 * (bcrypt/argon2) dilewati, sehingga aman dijalankan berulang kali.
 *
 * Pemakaian:
 *   php api/migrate-passwords.php                     # DB default (api/data/simlab.db)
 *   php api/migrate-passwords.php path/ke/simlab.db   # DB lain
 *
 * Catatan: untuk akun demo, password tetap sama (admin123, laboran123, dst.)
 * karena hash dibuat dari nilai plaintext yang tersimpan.
 */

require_once __DIR__ . '/config/database.php';

if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit("Script ini hanya boleh dijalankan dari CLI.\n");
}

$path = $argv[1] ?? null;
if ($path !== null) {
    $resolved = realpath($path);
    if ($resolved === false || !is_file($resolved)) {
        fwrite(STDERR, "File database tidak ditemukan: {$path}\n");
        exit(1);
    }

    $pdo = new PDO('sqlite:' . $resolved, null, null, [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
    $pdo->exec('PRAGMA foreign_keys = ON');
    $pdo->exec('PRAGMA busy_timeout = 5000');
} else {
    $pdo = Database::connect();
}

/** Cek apakah nilai sudah berupa hash password PHP. */
function password_is_hash(string $value): bool
{
    return preg_match('/^\$(2[aby]|argon2(ai|id))\$/', $value) === 1;
}

$rows = $pdo->query('SELECT id, email, password FROM users ORDER BY id')->fetchAll();

$migrated = 0;
$skipped  = 0;
$update   = $pdo->prepare('UPDATE users SET password = :password WHERE id = :id');

foreach ($rows as $row) {
    $stored = (string) $row['password'];
    if ($stored === '' || password_is_hash($stored)) {
        $skipped++;
        continue;
    }

    $update->execute([
        'password' => password_hash($stored, PASSWORD_DEFAULT),
        'id'       => (int) $row['id'],
    ]);
    $migrated++;
    echo "OK  {$row['email']} (id {$row['id']})\n";
}

echo "\nSelesai: {$migrated} password di-hash, {$skipped} sudah hash/dilewati.\n";
