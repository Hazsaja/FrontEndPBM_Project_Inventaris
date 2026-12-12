<?php
declare(strict_types=1);

require_once dirname(__DIR__) . '/config/database.php';
require_once dirname(__DIR__) . '/src/CategoryRepository.php';

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Accept');

function respond(int $status, array $body): never
{
    http_response_code($status);
    echo json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function fail(int $status, string $code, string $message, array $fields = []): never
{
    $error = ['code' => $code, 'message' => $message];
    if ($fields !== []) {
        $error['fields'] = $fields;
    }
    respond($status, ['error' => $error]);
}

function categoryPayload(array $category): array
{
    return [
        'id' => (int) $category['id'],
        'nama_kategori' => $category['nama_kategori'],
        'deskripsi' => $category['deskripsi'],
        'created_at' => $category['created_at'],
    ];
}

function requestJson(): array
{
    $raw = file_get_contents('php://input');
    if ($raw === false || trim($raw) === '') {
        return [];
    }
    try {
        $payload = json_decode($raw, false, 512, JSON_THROW_ON_ERROR);
    } catch (JsonException) {
        fail(400, 'invalid_json', 'Format JSON tidak valid.');
    }
    if (!$payload instanceof stdClass) {
        fail(400, 'invalid_json', 'Body harus berupa objek JSON.');
    }

    return get_object_vars($payload);
}

function validateCategory(array $payload): array
{
    $name = isset($payload['nama_kategori']) && is_string($payload['nama_kategori'])
        ? trim($payload['nama_kategori'])
        : '';
    $descriptionValue = $payload['deskripsi'] ?? null;
    if ($descriptionValue !== null && !is_string($descriptionValue)) {
        fail(422, 'validation_error', 'Validasi gagal.', [
            'deskripsi' => 'Deskripsi harus berupa teks.',
        ]);
    }
    $description = $descriptionValue === null ? null : trim($descriptionValue);

    $fields = [];
    if ($name === '') {
        $fields['nama_kategori'] = 'Nama kategori wajib diisi.';
    } elseif (mb_strlen($name) > 100) {
        $fields['nama_kategori'] = 'Nama kategori maksimal 100 karakter.';
    }
    if ($description !== null && mb_strlen($description) > 5000) {
        $fields['deskripsi'] = 'Deskripsi maksimal 5000 karakter.';
    }
    if ($fields !== []) {
        fail(422, 'validation_error', 'Validasi gagal.', $fields);
    }

    return [$name, $description === '' ? null : $description];
}

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

$path = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH) ?: '/';
$scriptName = parse_url($_SERVER['SCRIPT_NAME'] ?? '', PHP_URL_PATH) ?: '';
$scriptDirectory = str_replace('\\', '/', dirname($scriptName));
$scriptDirectory = $scriptDirectory === '.' || $scriptDirectory === '/'
    ? ''
    : rtrim($scriptDirectory, '/');
if (
    $scriptDirectory !== ''
    && ($path === $scriptDirectory || str_starts_with($path, $scriptDirectory . '/'))
) {
    $path = substr($path, strlen($scriptDirectory));
    if ($path === '') {
        $path = '/';
    }
}
$method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
if ($path === '/health') {
    respond(200, ['data' => ['status' => 'ok', 'module' => 'categories']]);
}

if (!preg_match('#^/api/categories(?:/([1-9][0-9]*))?/?$#', $path, $matches)) {
    fail(404, 'not_found', 'Endpoint tidak ditemukan.');
}

$id = isset($matches[1]) ? (int) $matches[1] : null;
try {
    $repository = new CategoryRepository(categoryDatabase());

    if ($id === null && $method === 'GET') {
        $categories = array_map('categoryPayload', $repository->all());
        respond(200, ['data' => $categories]);
    }

    if ($id !== null && $method === 'GET') {
        $category = $repository->find($id);
        if ($category === null) {
            fail(404, 'category_not_found', 'Kategori tidak ditemukan.');
        }
        respond(200, ['data' => categoryPayload($category)]);
    }

    if ($id === null && $method === 'POST') {
        [$name, $description] = validateCategory(requestJson());
        $category = $repository->create($name, $description);
        respond(201, ['data' => categoryPayload($category)]);
    }

    if ($id !== null && $method === 'PUT') {
        [$name, $description] = validateCategory(requestJson());
        $category = $repository->update($id, $name, $description);
        if ($category === null) {
            fail(404, 'category_not_found', 'Kategori tidak ditemukan.');
        }
        respond(200, ['data' => categoryPayload($category)]);
    }

    if ($id !== null && $method === 'DELETE') {
        if ($repository->find($id) === null) {
            fail(404, 'category_not_found', 'Kategori tidak ditemukan.');
        }
        $result = $repository->delete($id);
        if ($result !== 'deleted') {
            fail(409, 'category_in_use', $result ?? 'Kategori tidak dapat dihapus.');
        }
        respond(200, ['data' => ['id' => $id, 'deleted' => true]]);
    }

    header('Allow: GET, POST, PUT, DELETE, OPTIONS');
    fail(405, 'method_not_allowed', 'Method tidak didukung untuk endpoint ini.');
} catch (PDOException $exception) {
    $sqliteCode = (int) ($exception->errorInfo[1] ?? 0);
    if (str_contains($exception->getMessage(), 'UNIQUE constraint failed')) {
        fail(409, 'category_duplicate', 'Nama kategori sudah digunakan.', [
            'nama_kategori' => 'Nama kategori sudah digunakan.',
        ]);
    }
    if ($sqliteCode === 19) {
        fail(409, 'category_conflict', 'Data kategori masih terhubung dengan data lain.');
    }
    error_log('[category-api] Database error: ' . $exception->getMessage());
    fail(500, 'database_error', 'Terjadi kesalahan pada database.');
} catch (CategoryNameConflictException $exception) {
    fail(409, 'category_duplicate', $exception->getMessage(), [
        'nama_kategori' => $exception->getMessage(),
    ]);
} catch (Throwable $exception) {
    error_log('[category-api] Unexpected error: ' . $exception->getMessage());
    fail(500, 'server_error', 'Terjadi kesalahan pada server.');
}
