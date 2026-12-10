<?php
declare(strict_types=1);

$root = dirname(__DIR__);
$public = $root . '/public';
$databasePath = sys_get_temp_dir() . DIRECTORY_SEPARATOR
    . 'simlab-category-test-' . bin2hex(random_bytes(5)) . '.sqlite';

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
$passed = 0;

function startServer(string $public, string $databasePath, int $port, &$pipes)
{
    $environment = getenv();
    $environment['CATEGORY_SQLITE_PATH'] = $databasePath;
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
    $server = startServer($public, $databasePath, $port, $serverPipes);

    [$status, $body] = requestApi($baseUrl, 'GET', '/api/categories');
    check($status === 200 && is_array($body['data'] ?? null)
        && count($body['data']) >= 5, 'menampilkan kategori seed dari SQLite');

    [$status, $body] = requestApi($baseUrl, 'POST', '/api/categories', [
        'nama_kategori' => 'Kategori Test Persisten',
        'deskripsi' => 'Kategori untuk uji API',
    ]);
    $createdId = (int) ($body['data']['id'] ?? 0);
    check($status === 201 && $createdId > 0, 'menambah kategori');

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

    echo "\nLULUS: $passed pemeriksaan endpoint kategori.\n";
} catch (Throwable $error) {
    fwrite(STDERR, $error->getMessage() . "\n");
    $exitCode = 1;
} finally {
    if (is_resource($server)) {
        stopServer($server, $serverPipes);
    }
    foreach ([$databasePath, $databasePath . '-shm', $databasePath . '-wal'] as $file) {
        if (is_file($file)) {
            unlink($file);
        }
    }
}

exit($exitCode ?? 0);
