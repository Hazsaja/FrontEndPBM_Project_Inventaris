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
    header('Access-Control-Allow-Headers: Content-Type');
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
    $allowed = ['barang', 'kategori', 'lokasi'];
    if (!in_array($table, $allowed, true)) {
        json_error('Tabel tidak dikenal.', 500);
    }

    $stmt = $pdo->prepare("SELECT id FROM {$table} WHERE id = :id");
    $stmt->execute(['id' => $id]);
    if ($stmt->fetch() === false) {
        json_error("{$label} dengan id {$id} tidak ditemukan.", 404);
    }
}
