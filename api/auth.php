<?php
declare(strict_types=1);

/**
 * Autentikasi: login, sesi saat ini, logout, ubah profil, ubah password.
 *
 * Token dikirim sebagai: Authorization: Bearer <token>
 * Password diperiksa dengan password_verify() terhadap hash bcrypt di
 * tabel users (simlab.db).
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

try {
    handle_options();
    $pdo = Database::connect();
    $method = api_method();
    $action = (string) ($_GET['action'] ?? body_value('action', 'login'));

    if ($action === 'login') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung untuk login.', 405);
        }

        $email = strtolower(str_field('email', 150, true));
        $password = (string) body_value('password', '');
        if ($password === '') {
            json_error('Password wajib diisi.', 422);
        }

        $stmt = $pdo->prepare('SELECT * FROM users WHERE lower(email) = :email LIMIT 1');
        $stmt->execute(['email' => $email]);
        $user = $stmt->fetch();

        if ($user === false || !password_verify($password, (string) $user['password'])) {
            json_error('Email atau password salah.', 401);
        }

        $session = issue_token($pdo, (int) $user['id']);
        log_activity($pdo, (int) $user['id'], 'Login ke sistem');

        json_success(
            [
                'user'       => public_user($user),
                'token'      => $session['token'],
                'expires_at' => $session['expires_at'],
            ],
            200,
            'Login berhasil.'
        );
    }

    if ($action === 'me') {
        if ($method !== 'GET') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        json_success(['user' => public_user($current)]);
    }

    if ($action === 'logout') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);

        $stmt = $pdo->prepare('DELETE FROM tokens WHERE id = :id');
        $stmt->execute(['id' => (int) $current['token_id']]);
        log_activity($pdo, (int) $current['id'], 'Logout dari sistem');

        json_success(null, 200, 'Logout berhasil.');
    }

    if ($action === 'update-profile') {
        if ($method !== 'POST' && $method !== 'PUT') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        $userId = (int) $current['id'];

        $nama = str_field('nama', 100, true);
        $email = strtolower(str_field('email', 150, true));
        $noHp = str_field('no_hp', 20, false, '');

        // Aturan kelas/angkatan mengikuti role: hanya mahasiswa yang wajib
        // mengisi; admin dan laboran selalu kosong.
        if ((string) $current['role'] === 'mahasiswa') {
            $kelas = str_field('kelas', 20, true);
            $angkatan = str_field('angkatan', 10, true);
        } else {
            $kelas = '';
            $angkatan = '';
        }

        $stmt = $pdo->prepare(
            'SELECT id FROM users WHERE lower(email) = :email AND id <> :id LIMIT 1'
        );
        $stmt->execute(['email' => $email, 'id' => $userId]);
        if ($stmt->fetch() !== false) {
            json_error('Email sudah digunakan oleh akun lain.', 409);
        }

        $stmt = $pdo->prepare(
            'UPDATE users
             SET nama = :nama, email = :email, no_hp = :no_hp,
                 kelas = :kelas, angkatan = :angkatan
             WHERE id = :id'
        );
        $stmt->execute([
            'nama'     => $nama,
            'email'    => $email,
            'no_hp'    => $noHp === '' ? null : $noHp,
            'kelas'    => $kelas === '' ? null : $kelas,
            'angkatan' => $angkatan === '' ? null : $angkatan,
            'id'       => $userId,
        ]);

        $stmt = $pdo->prepare('SELECT * FROM users WHERE id = :id');
        $stmt->execute(['id' => $userId]);
        $user = $stmt->fetch();

        log_activity($pdo, $userId, 'Memperbarui profil');
        json_success(['user' => public_user($user)], 200, 'Profil berhasil disimpan.');
    }

    if ($action === 'change-password') {
        if ($method !== 'POST' && $method !== 'PUT') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);

        $oldPassword = (string) body_value('old_password', '');
        $newPassword = (string) body_value('new_password', '');

        if ($oldPassword === '') {
            json_error('Password lama wajib diisi.', 422);
        }
        if (strlen($newPassword) < 8) {
            json_error('Password baru minimal 8 karakter.', 422);
        }
        if (!password_verify($oldPassword, (string) $current['password'])) {
            json_error('Password lama tidak sesuai.', 401);
        }

        $hash = password_hash($newPassword, PASSWORD_DEFAULT);
        $stmt = $pdo->prepare('UPDATE users SET password = :password WHERE id = :id');
        $stmt->execute(['password' => $hash, 'id' => (int) $current['id']]);

        // Cabut token lain supaya sesi di perangkat lama tidak berlaku lagi.
        $stmt = $pdo->prepare('DELETE FROM tokens WHERE user_id = :user_id AND id <> :token_id');
        $stmt->execute([
            'user_id'  => (int) $current['id'],
            'token_id' => (int) $current['token_id'],
        ]);

        log_activity($pdo, (int) $current['id'], 'Mengubah password');
        json_success(null, 200, 'Password berhasil diubah.');
    }

    json_error('Aksi "' . $action . '" tidak dikenal.', 404);
} catch (PDOException $e) {
    json_error('Kesalahan database: ' . $e->getMessage(), 500);
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
