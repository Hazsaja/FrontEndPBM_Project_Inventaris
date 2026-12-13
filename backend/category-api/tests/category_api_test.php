<?php
declare(strict_types=1);

$root = dirname(__DIR__);
$public = $root . '/public';
$projectRoot = dirname(__DIR__, 3);
$sourceDatabasePath = $projectRoot . DIRECTORY_SEPARATOR . 'api'
    . DIRECTORY_SEPARATOR . 'data' . DIRECTORY_SEPARATOR . 'simlab.db';
$databasePath = sys_get_temp_dir() . DIRECTORY_SEPARATOR
    . 'simlab-category-test-' . bin2hex(random_bytes(5)) . '.sqlite';
$sourceHash = hash_file('sha256', $sourceDatabasePath);
if ($sourceHash === false || !copy($sourceDatabasePath, $databasePath)) {
    fwrite(STDERR, "Database SIMLAB tidak dapat disalin untuk pengujian.\n");
    exit(1);
}
putenv('DB_PATH=' . $databasePath);
require_once $projectRoot . DIRECTORY_SEPARATOR . 'api'
    . DIRECTORY_SEPARATOR . 'config' . DIRECTORY_SEPARATOR . 'database.php';
require_once $root . DIRECTORY_SEPARATOR . 'config'
    . DIRECTORY_SEPARATOR . 'database.php';

$socket = stream_socket_server('tcp://127.0.0.1:0', $errno, $error);
if ($socket === false) {
    fwrite(STDERR, "Tidak dapat memilih port uji: $error\n");
    exit(1);
}
$address = stream_socket_get_name($socket, false);
fclose($socket);
$port = (int) substr(strrchr($address, ':'), 1);
$baseUrl = "http://127.0.0.1:$port";
$server = null;
$serverPipes = [];
$mainPdo = null;
$passed = 0;

function startServer(string $public, string $databasePath, int $port, &$pipes)
{
    $environment = getenv();
    $environment['DB_PATH'] = $databasePath;
    $descriptors = [
        0 => ['pipe', 'r'],
        1 => ['pipe', 'w'],
        2 => ['pipe', 'w'],
    ];
    $process = proc_open(
        [PHP_BINARY, '-S', "127.0.0.1:$port", '-t', $public, $public . '/index.php'],
        $descriptors,
        $pipes,
        $public,
        $environment
    );
    if (!is_resource($process)) {
        throw new RuntimeException('Tidak dapat menjalankan PHP test server.');
    }
    stream_set_blocking($pipes[1], false);
    stream_set_blocking($pipes[2], false);

    for ($attempt = 0; $attempt < 50; $attempt++) {
        $connection = @fsockopen('127.0.0.1', $port, $errno, $error, 0.1);
        if ($connection !== false) {
            fclose($connection);
            return $process;
        }
        usleep(100000);
    }
    stopServer($process, $pipes);
    throw new RuntimeException('PHP test server tidak siap.');
}

function stopServer($process, array &$pipes): void
{
    if (!is_resource($process)) {
        return;
    }
    proc_terminate($process);
    foreach ($pipes as $pipe) {
        if (is_resource($pipe)) {
            fclose($pipe);
        }
    }
    proc_close($process);
}

function requestApi(string $baseUrl, string $method, string $path, ?array $body = null): array
{
    $headers = "Accept: application/json\r\n";
    $content = '';
    if ($body !== null) {
        $headers .= "Content-Type: application/json\r\n";
        $content = json_encode($body, JSON_THROW_ON_ERROR);
    }
    $context = stream_context_create([
        'http' => [
            'method' => $method,
            'header' => $headers,
            'content' => $content,
            'ignore_errors' => true,
            'timeout' => 5,
        ],
    ]);
    $responseBody = file_get_contents($baseUrl . $path, false, $context);
    $responseHeaders = $http_response_header ?? [];
    preg_match('/\s(\d{3})\s/', $responseHeaders[0] ?? '', $matches);
    $status = isset($matches[1]) ? (int) $matches[1] : 0;

    return [$status, json_decode($responseBody ?: '', true)];
}

function check(bool $condition, string $label): void
{
    global $passed;
    if (!$condition) {
        throw new RuntimeException("GAGAL: $label");
    }
    $passed++;
    echo "OK: $label\n";
}

try {
    $mainPdo = Database::connect();
    check($mainPdo === categoryDatabase()
        && (int) $mainPdo->query('PRAGMA foreign_keys')->fetchColumn() === 1,
        'backend utama dan API kategori memakai koneksi database uji yang sama');

    $server = startServer($public, $databasePath, $port, $serverPipes);

    [$status, $body] = requestApi($baseUrl, 'GET', '/api/categories');
    check($status === 200 && is_array($body['data'] ?? null)
        && count($body['data']) >= 4
        && ($body['data'][0]['nama_kategori'] ?? '') !== '',
        'menampilkan kategori yang sudah ada di database pusat');
    $existingCategoryName = $body['data'][0]['nama_kategori'];

    $fixturePdo = new PDO('sqlite:' . $databasePath, null, null, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::SQLITE_ATTR_OPEN_FLAGS => PDO::SQLITE_OPEN_READONLY,
    ]);
    $usedCategoryId = (int) $fixturePdo->query(
        'SELECT id FROM categories
         WHERE id IN (SELECT id_kategori FROM items WHERE id_kategori IS NOT NULL)
         ORDER BY id LIMIT 1'
    )->fetchColumn();
    check($usedCategoryId > 0, 'fixture memiliki kategori yang digunakan oleh items');
    [$status] = requestApi($baseUrl, 'DELETE', "/api/categories/$usedCategoryId");
    check($status === 409, 'menolak penghapusan kategori yang dipakai items');
    [$status, $body] = requestApi($baseUrl, 'GET', "/api/categories/$usedCategoryId");
    check($status === 200 && (int) ($body['data']['id'] ?? 0) === $usedCategoryId,
        'kategori yang dipakai items tetap tersedia');
    $fixturePdo = null;

    [$status, $body] = requestApi($baseUrl, 'POST', '/api/categories', [
        'nama_kategori' => 'Kategori Test Persisten',
        'deskripsi' => 'Kategori untuk uji API',
    ]);
    $createdId = (int) ($body['data']['id'] ?? 0);
    check($status === 201 && $createdId > 0, 'menambah kategori');

    [$status] = requestApi(
        $baseUrl,
        'PUT',
        "/api/categories/$createdId",
        ['nama_kategori' => $existingCategoryName]
    );
    check($status === 409, 'menolak nama duplikat saat mengedit kategori');

    [$status] = requestApi($baseUrl, 'POST', '/api/categories', [
        'nama_kategori' => '   ',
        'deskripsi' => '',
    ]);
    check($status === 422, 'menolak nama kategori kosong');

    [$status, $body] = requestApi($baseUrl, 'POST', '/api/categories', [
        'nama_kategori' => 'Kategori Test List Body',
    ]);
    check($status === 201, 'menerima body JSON berbentuk object');
    [$status] = requestApi(
        $baseUrl,
        'DELETE',
        '/api/categories/' . (int) ($body['data']['id'] ?? 0)
    );
    check($status === 200, 'membersihkan kategori uji object JSON');

    [$status] = requestApi($baseUrl, 'POST', '/api/categories', [1, 2]);
    check($status === 400, 'menolak body JSON berbentuk array/list');

    [$status] = requestApi($baseUrl, 'POST', '/api/categories', [
        'nama_kategori' => 'kategori test persisten',
        'deskripsi' => '',
    ]);
    check($status === 409, 'menolak nama duplikat tanpa membedakan kapitalisasi');

    [$status, $body] = requestApi(
        $baseUrl,
        'PUT',
        "/api/categories/$createdId",
        [
            'nama_kategori' => 'Kategori Test Diperbarui',
            'deskripsi' => 'Deskripsi hasil edit',
        ]
    );
    check($status === 200
        && ($body['data']['nama_kategori'] ?? '') === 'Kategori Test Diperbarui',
        'mengedit kategori');

    [$status, $body] = requestApi($baseUrl, 'GET', "/api/categories/$createdId");
    check($status === 200
        && ($body['data']['deskripsi'] ?? '') === 'Deskripsi hasil edit',
        'menampilkan detail kategori');

    stopServer($server, $serverPipes);
    $server = startServer($public, $databasePath, $port, $serverPipes);
    [$status, $body] = requestApi($baseUrl, 'GET', "/api/categories/$createdId");
    check($status === 200
        && ($body['data']['nama_kategori'] ?? '') === 'Kategori Test Diperbarui',
        'data bertahan setelah server dimulai ulang');

    [$status, $body] = requestApi($baseUrl, 'DELETE', "/api/categories/$createdId");
    check($status === 200 && ($body['data']['deleted'] ?? false) === true,
        'menghapus kategori yang tidak digunakan');

    [$status] = requestApi($baseUrl, 'GET', "/api/categories/$createdId");
    check($status === 404, 'kategori terhapus tidak lagi ditemukan');

    check(hash_file('sha256', $sourceDatabasePath) === $sourceHash,
        'database pusat asli tidak berubah selama pengujian');
    echo "\nLULUS: $passed pemeriksaan endpoint kategori.\n";
} catch (Throwable $error) {
    fwrite(STDERR, $error->getMessage() . "\n");
    $exitCode = 1;
} finally {
    $fixturePdo = null;
    if (is_resource($server)) {
        stopServer($server, $serverPipes);
    }
    $mainPdo = null;
    if (class_exists(Database::class, false)) {
        $connection = new ReflectionProperty(Database::class, 'pdo');
        $connection->setAccessible(true);
        $connection->setValue(null, null);
    }
    foreach ([$databasePath, $databasePath . '-shm', $databasePath . '-wal'] as $file) {
        if (is_file($file)) {
            unlink($file);
        }
    }
}

exit($exitCode ?? 0);
