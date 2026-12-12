<?php
declare(strict_types=1);

/**
 * CRUD data user (khusus admin).
 * Semua endpoint membutuhkan header Authorization: Bearer <token>.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

function user_exists(PDO $pdo, int $id): array
{
    $stmt = $pdo->prepare('SELECT * FROM users WHERE id = :id');
    $stmt->execute(['id' => $id]);
    $row = $stmt->fetch();
    if ($row === false) {
        json_error('User tidak ditemukan.', 404);
    }
    return $row;
}

function ensure_unique_user(
    PDO $pdo,
    string $email,
    ?string $npm,
    ?int $exceptId = null
): void {
    $sql = 'SELECT id FROM users WHERE lower(email) = :email';
    $params = ['email' => strtolower($email)];
    if ($exceptId !== null) {
        $sql .= ' AND id <> :id';
        $params['id'] = $exceptId;
    }
    $stmt = $pdo->prepare($sql . ' LIMIT 1');
    $stmt->execute($params);
    if ($stmt->fetch() !== false) {
        json_error('Email sudah digunakan oleh akun lain.', 409);
    }

    if ($npm !== null) {
        $sql = 'SELECT id FROM users WHERE npm = :npm';
        $params = ['npm' => $npm];
        if ($exceptId !== null) {
            $sql .= ' AND id <> :id';
            $params['id'] = $exceptId;
        }
        $stmt = $pdo->prepare($sql . ' LIMIT 1');
        $stmt->execute($params);
        if ($stmt->fetch() !== false) {
            json_error('NPM / NIDN sudah terdaftar.', 409);
        }
    }
}

/**
 * Validasi & kumpulkan field user.
 *
 * Saat tambah ($isCreate = true), role diambil dari request. Saat edit, role
 * tidak boleh berubah: nilai yang dikirim harus sama dengan role lama.
 * Mahasiswa wajib mengisi kelas & angkatan; role lain selalu dikosongkan.
 */
function user_fields(array $existing = [], bool $isCreate = false): array
{
    $nama = str_field('nama', 100, true);
    $npm = str_field('npm', 30, false, '');
    $email = strtolower(str_field('email', 150, true));
    $noHp = str_field('no_hp', 20, false, '');

    if ($isCreate) {
        $role = str_field('role', 20, false, 'mahasiswa');
        if (!valid_role($role)) {
            json_error('Role harus admin, laboran, atau mahasiswa.', 422);
        }
    } else {
        $role = (string) $existing['role'];
        $requestedRole = str_field('role', 20, false, '');
        if ($requestedRole !== '' && $requestedRole !== $role) {
            json_error('Role tidak dapat diubah saat edit.', 422);
        }
    }

    if ($role === 'mahasiswa') {
        $kelas = str_field('kelas', 20, true);
        $angkatan = str_field('angkatan', 10, true);
    } else {
        // Admin dan laboran tidak memiliki kelas/angkatan.
        $kelas = '';
        $angkatan = '';
    }

    return [
        'nama'     => $nama,
        'npm'      => $npm === '' ? null : $npm,
        'email'    => $email,
        'role'     => $role,
        'kelas'    => $kelas === '' ? null : $kelas,
        'angkatan' => $angkatan === '' ? null : $angkatan,
        'no_hp'    => $noHp === '' ? null : $noHp,
    ];
}

try {
    handle_options();
    $pdo = Database::connect();
    $method = api_method();
    $action = (string) ($_GET['action'] ?? body_value('action', ''));

    if ($action === 'reset-password') {
        if ($method !== 'PATCH' && $method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        require_auth($pdo, ['admin']);
        $id = request_id();
        $existing = user_exists($pdo, $id);

        $password = (string) body_value('password', '');
        if (strlen($password) < 8) {
            json_error('Password minimal 8 karakter.', 422);
        }

        $stmt = $pdo->prepare('UPDATE users SET password = :password WHERE id = :id');
        $stmt->execute([
            'password' => password_hash($password, PASSWORD_DEFAULT),
            'id'       => $id,
        ]);

        // Paksa user login ulang di semua perangkat.
        $stmt = $pdo->prepare('DELETE FROM tokens WHERE user_id = :user_id');
        $stmt->execute(['user_id' => $id]);

        log_activity($pdo, (int) $existing['id'], 'Password direset oleh admin');
        json_success(['id' => $id], 200, 'Password user berhasil direset.');
    }

    if ($method === 'GET') {
        require_auth($pdo, ['admin']);

        $where = [];
        $params = [];

        $role = trim((string) ($_GET['role'] ?? ''));
        if ($role !== '') {
            if (!valid_role($role)) {
                json_error('Filter role tidak valid.', 422);
            }
            $where[] = 'role = :role';
            $params['role'] = $role;
        }

        $q = trim((string) ($_GET['q'] ?? ''));
        if ($q !== '') {
            $where[] = '(nama LIKE :q OR npm LIKE :q OR email LIKE :q)';
            $params['q'] = '%' . $q . '%';
        }

        $sql = 'SELECT * FROM users';
        if ($where !== []) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY role ASC, nama ASC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = $stmt->fetchAll();

        json_success([
            'users' => array_map('public_user', $rows),
            'total' => count($rows),
        ]);
    }

    if ($method === 'POST') {
        $admin = require_auth($pdo, ['admin']);
        $data = user_fields([], true);

        $password = (string) body_value('password', '');
        if (strlen($password) < 8) {
            json_error('Password minimal 8 karakter.', 422);
        }

        ensure_unique_user($pdo, $data['email'], $data['npm']);

        $stmt = $pdo->prepare(
            'INSERT INTO users (nama, npm, email, password, role, kelas, angkatan, no_hp)
             VALUES (:nama, :npm, :email, :password, :role, :kelas, :angkatan, :no_hp)'
        );
        $stmt->execute($data + [
            'password' => password_hash($password, PASSWORD_DEFAULT),
        ]);
        $id = (int) $pdo->lastInsertId();

        log_activity($pdo, (int) $admin['id'], 'Menambahkan user ' . $data['email']);
        json_success(public_user(user_exists($pdo, $id)), 201, 'User berhasil ditambahkan.');
    }

    if ($method === 'PUT' || $method === 'PATCH') {
        require_auth($pdo, ['admin']);
        $id = request_id();
        $existing = user_exists($pdo, $id);
        $data = user_fields($existing);

        ensure_unique_user($pdo, $data['email'], $data['npm'], $id);

        $stmt = $pdo->prepare(
            'UPDATE users
             SET nama = :nama, npm = :npm, email = :email, role = :role,
                 kelas = :kelas, angkatan = :angkatan, no_hp = :no_hp
             WHERE id = :id'
        );
        $stmt->execute($data + ['id' => $id]);

        log_activity($pdo, (int) $existing['id'], 'Memperbarui data user ' . $data['email']);
        json_success(public_user(user_exists($pdo, $id)), 200, 'Data user berhasil diperbarui.');
    }

    if ($method === 'DELETE') {
        $admin = require_auth($pdo, ['admin']);
        $id = request_id();
        $existing = user_exists($pdo, $id);

        if ((int) $admin['id'] === $id) {
            json_error('Akun yang sedang digunakan tidak dapat dihapus.', 409);
        }

        $stmt = $pdo->prepare('SELECT COUNT(*) FROM peminjaman WHERE user_id = :id');
        $stmt->execute(['id' => $id]);
        if ((int) $stmt->fetchColumn() > 0) {
            json_error('User tidak dapat dihapus karena masih memiliki riwayat peminjaman.', 409);
        }

        $stmt = $pdo->prepare('DELETE FROM users WHERE id = :id');
        $stmt->execute(['id' => $id]);

        log_activity($pdo, (int) $admin['id'], 'Menghapus user ' . $existing['email']);
        json_success(['id' => $id], 200, 'User berhasil dihapus.');
    }

    json_error('Metode ' . $method . ' tidak didukung.', 405);
} catch (PDOException $e) {
    json_error('Kesalahan database: ' . $e->getMessage(), 500);
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
