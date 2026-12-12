<?php
declare(strict_types=1);

/** Helper umum untuk response JSON dan pembacaan input request. */

function api_method(): string
{
    return strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
}

/** Body JSON, dengan fallback ke form-encoded. */
function request_body(): array
{
    static $body = null;
    if ($body !== null) {
        return $body;
    }

    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        $body = $_POST;
        return $body;
    }

    $decoded = json_decode($raw, true);
    $body = is_array($decoded) ? $decoded : [];
    return $body;
}

/** Ambil nilai dari body, atau query string sebagai fallback. */
function body_value(string $key, mixed $default = null): mixed
{
    $body = request_body();
    if (array_key_exists($key, $body)) {
        return $body[$key];
    }
    if (isset($_GET[$key])) {
        return $_GET[$key];
    }
    return $default;
}

function json_out(array $payload, int $status = 200): never
{
    http_response_code($status);
    header('Content-Type: application/json; charset=utf-8');
    header('Access-Control-Allow-Origin: *');
    header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization');
    echo json_encode($payload, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function json_success(mixed $data, int $status = 200, string $message = 'OK'): never
{
    json_out(['success' => true, 'message' => $message, 'data' => $data], $status);
}

function json_error(string $message, int $status = 400): never
{
    json_out(['success' => false, 'error' => $message], $status);
}

function str_field(string $key, int $maxLen, bool $required = false, string $default = ''): string
{
    $value = body_value($key, $default);
    if ($value === null || (!is_scalar($value))) {
        if ($required) {
            json_error("Field {$key} wajib diisi.", 422);
        }
        return $default;
    }

    $text = trim((string) $value);
    if ($required && $text === '') {
        json_error("Field {$key} wajib diisi.", 422);
    }

    $length = function_exists('mb_strlen') ? mb_strlen($text, 'UTF-8') : strlen($text);
    if ($length > $maxLen) {
        json_error("Field {$key} maksimal {$maxLen} karakter.", 422);
    }
    return $text;
}

function int_field(string $key, bool $required = false, int $default = 0, int $min = 0): int
{
    $value = body_value($key, $default);
    if ($value === null || $value === '') {
        if ($required) {
            json_error("Field {$key} wajib diisi.", 422);
        }
        return $default;
    }
    if (!is_numeric($value)) {
        json_error("Field {$key} harus berupa angka.", 422);
    }

    $number = (int) $value;
    if ($number < $min) {
        json_error("Field {$key} minimal {$min}.", 422);
    }
    return $number;
}

/** id bisa dikirim lewat query (?id=1) atau body JSON. */
function request_id(): int
{
    $value = $_GET['id'] ?? body_value('id', null);
    if ($value === null || !is_numeric($value) || (int) $value <= 0) {
        json_error('Parameter id tidak valid.', 422);
    }
    return (int) $value;
}

/** Pastikan baris pada tabel master ada. Nama tabel hanya dari daftar tetap. */
function ensure_exists(PDO $pdo, string $table, int $id, string $label): void
{
    $allowed = ['items', 'categories', 'locations', 'laboratorium'];
    if (!in_array($table, $allowed, true)) {
        json_error('Tabel tidak dikenal.', 500);
    }

    $stmt = $pdo->prepare("SELECT id FROM {$table} WHERE id = :id");
    $stmt->execute(['id' => $id]);
    if ($stmt->fetch() === false) {
        json_error("{$label} dengan id {$id} tidak ditemukan.", 404);
    }
}

/** Tangani preflight CORS sebelum request diproses. */
function handle_options(): void
{
    if (api_method() === 'OPTIONS') {
        http_response_code(204);
        // Preflight CORS harus memiliki header yang sama dengan json_out(),
        // kalau tidak Chrome memblokir request POST/PUT sebelum dikirim.
        header('Access-Control-Allow-Origin: *');
        header('Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS');
        header('Access-Control-Allow-Headers: Content-Type, Authorization');
        header('Access-Control-Max-Age: 86400');
        exit;
    }
}

/** Ambil token Bearer dari header Authorization. */
function bearer_token(): ?string
{
    $header = $_SERVER['HTTP_AUTHORIZATION']
        ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
        ?? '';

    if ($header === '' && function_exists('getallheaders')) {
        foreach (getallheaders() as $name => $value) {
            if (strcasecmp((string) $name, 'Authorization') === 0) {
                $header = (string) $value;
                break;
            }
        }
    }

    if (preg_match('/^Bearer\s+(.+)$/i', trim($header), $matches) !== 1) {
        return null;
    }
    return trim($matches[1]);
}

function token_hash(string $token): string
{
    return hash('sha256', $token);
}

/** Data user yang aman dikirim ke klien (tanpa password). */
function public_user(array $row): array
{
    return [
        'id'       => (int) $row['id'],
        'nama'     => (string) $row['nama'],
        'npm'      => ($row['npm'] === null || $row['npm'] === '') ? null : (string) $row['npm'],
        'email'    => (string) $row['email'],
        'role'     => (string) $row['role'],
        'kelas'    => (string) ($row['kelas'] ?? ''),
        'angkatan' => (string) ($row['angkatan'] ?? ''),
        'no_hp'    => (string) ($row['no_hp'] ?? ''),
        'foto'     => $row['foto'] ?? null,
    ];
}

function valid_role(string $role): bool
{
    return in_array($role, ['admin', 'laboran', 'mahasiswa'], true);
}

/**
 * Validasi token Bearer dan kembalikan baris user + token_id.
 *
 * @param list<string> $roles Role yang diizinkan; kosong berarti semua role.
 */
function require_auth(PDO $pdo, array $roles = []): array
{
    $token = bearer_token();
    if ($token === null) {
        json_error('Token tidak ditemukan. Silakan login ulang.', 401);
    }

    $stmt = $pdo->prepare(
        "SELECT t.id AS token_id, u.*
         FROM tokens t
         JOIN users u ON u.id = t.user_id
         WHERE t.token_hash = :hash
           AND t.expires_at > datetime('now')
         LIMIT 1"
    );
    $stmt->execute(['hash' => token_hash($token)]);
    $row = $stmt->fetch();

    if ($row === false) {
        json_error('Sesi tidak valid atau sudah kedaluwarsa. Silakan login ulang.', 401);
    }
    if ($roles !== [] && !in_array($row['role'], $roles, true)) {
        json_error('Anda tidak memiliki akses ke fitur ini.', 403);
    }

    return $row;
}

/** Buat token acak; yang disimpan di database hanya hash SHA-256-nya. */
function issue_token(PDO $pdo, int $userId, int $days = 7): array
{
    $token = bin2hex(random_bytes(32));
    $expiresAt = gmdate('Y-m-d H:i:s', time() + ($days * 86400));

    $pdo->exec("DELETE FROM tokens WHERE expires_at <= datetime('now')");

    $stmt = $pdo->prepare(
        'INSERT INTO tokens (user_id, token_hash, expires_at)
         VALUES (:user_id, :hash, :expires_at)'
    );
    $stmt->execute([
        'user_id'    => $userId,
        'hash'       => token_hash($token),
        'expires_at' => $expiresAt,
    ]);

    return [
        'token'      => $token,
        'expires_at' => $expiresAt,
    ];
}

function log_activity(PDO $pdo, ?int $userId, string $aktivitas): void
{
    $stmt = $pdo->prepare(
        'INSERT INTO activity_logs (user_id, aktivitas) VALUES (:user_id, :aktivitas)'
    );
    $stmt->execute([
        'user_id'    => $userId,
        'aktivitas'  => $aktivitas,
    ]);
}
