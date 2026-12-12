<?php
declare(strict_types=1);

/**
 * API Peminjaman & Pengembalian barang lab.
 *
 * Status DB peminjaman: pending | disetujui | ditolak | dikembalikan
 * Status UI (Flutter):  menunggu | dipinjam | menungguKembali | selesai | ditolak
 *
 * "menungguKembali" direpresentasikan sebagai: peminjaman.status = 'disetujui'
 * DAN ada baris pengembalian berstatus 'menunggu' untuk peminjaman tersebut.
 */

require_once __DIR__ . '/config/database.php';
require_once __DIR__ . '/helpers.php';

function peminjaman_select_sql(): string
{
    return "SELECT
                p.id,
                p.user_id,
                u.nama  AS peminjam,
                u.npm   AS npm,
                p.item_id,
                i.nama_barang AS barang,
                i.kode_barang,
                p.jumlah,
                p.keperluan,
                p.tanggal_pinjam,
                p.tanggal_kembali,
                p.status AS status_db,
                p.catatan,
                p.created_at,
                pg.id     AS pengembalian_id,
                pg.status AS pengembalian_status,
                pg.tanggal_pengembalian,
                pg.catatan AS catatan_pengembalian
            FROM peminjaman p
            JOIN users u ON u.id = p.user_id
            JOIN items i ON i.id = p.item_id
            LEFT JOIN pengembalian pg
                ON pg.id = (
                    SELECT id FROM pengembalian
                    WHERE peminjaman_id = p.id
                    ORDER BY id DESC LIMIT 1
                )";
}

function map_status(string $statusDb, ?string $pengembalianStatus): string
{
    if ($statusDb === 'disetujui' && $pengembalianStatus === 'menunggu') {
        return 'menunggu_kembali';
    }
    return match ($statusDb) {
        'pending'      => 'menunggu',
        'disetujui'    => 'dipinjam',
        'dikembalikan' => 'selesai',
        'ditolak'      => 'ditolak',
        default        => $statusDb,
    };
}

function normalize_peminjaman(array $row): array
{
    $statusDb = (string) $row['status_db'];
    $pgStatus = isset($row['pengembalian_status']) ? (string) $row['pengembalian_status'] : null;

    // Catatan yang ditampilkan: utamakan catatan pengembalian saat alur pengembalian.
    $catatan = (string) ($row['catatan'] ?? '');
    if ($pgStatus !== null && $pgStatus !== '' && $pgStatus !== 'ditolak') {
        $catatanPg = (string) ($row['catatan_pengembalian'] ?? '');
        if ($catatanPg !== '') {
            $catatan = $catatanPg;
        }
    } elseif ($pgStatus === 'ditolak') {
        $catatanPg = (string) ($row['catatan_pengembalian'] ?? '');
        if ($catatanPg !== '') {
            $catatan = $catatanPg;
        }
    }

    return [
        'id'                    => (int) $row['id'],
        'user_id'               => (int) $row['user_id'],
        'peminjam'              => (string) $row['peminjam'],
        'npm'                   => (string) ($row['npm'] ?? ''),
        'item_id'               => (int) $row['item_id'],
        'barang'                => (string) $row['barang'],
        'kode_barang'           => (string) ($row['kode_barang'] ?? ''),
        'jumlah'                => (int) $row['jumlah'],
        'keperluan'             => (string) ($row['keperluan'] ?? ''),
        'tanggal_pinjam'        => (string) $row['tanggal_pinjam'],
        'tanggal_kembali'       => (string) $row['tanggal_kembali'],
        'status'                => map_status($statusDb, $pgStatus),
        'status_db'             => $statusDb,
        'catatan'               => $catatan,
        'pengembalian_id'       => $row['pengembalian_id'] === null ? null : (int) $row['pengembalian_id'],
        'pengembalian_status'   => $pgStatus,
        'tanggal_pengembalian'  => $row['tanggal_pengembalian'] ?? null,
        'created_at'            => $row['created_at'] ?? null,
    ];
}

function get_peminjaman(PDO $pdo, int $id): ?array
{
    $stmt = $pdo->prepare(peminjaman_select_sql() . ' WHERE p.id = :id LIMIT 1');
    $stmt->execute(['id' => $id]);
    $row = $stmt->fetch();
    return $row === false ? null : $row;
}

function get_peminjaman_or_404(PDO $pdo, int $id): array
{
    $row = get_peminjaman($pdo, $id);
    if ($row === null) {
        json_error('Data peminjaman tidak ditemukan.', 404);
    }
    return $row;
}

function assert_owner_or_admin(array $current, array $row): void
{
    $role = (string) $current['role'];
    $isAdmin = ($role === 'admin' || $role === 'laboran');
    if (!$isAdmin && (int) $current['id'] !== (int) $row['user_id']) {
        json_error('Anda tidak memiliki akses ke data ini.', 403);
    }
}

function parse_date_field(string $key, bool $required = true): string
{
    $value = str_field($key, 30, $required, '');
    if ($value === '') {
        return '';
    }
    $dt = DateTime::createFromFormat('Y-m-d', $value);
    $errors = DateTime::getLastErrors();
    if ($dt === false || ($errors !== false && ($errors['warning_count'] > 0 || $errors['error_count'] > 0))) {
        json_error("Field {$key} harus berformat YYYY-MM-DD.", 422);
    }
    return $dt->format('Y-m-d');
}

function active_borrowed_qty(PDO $pdo, int $itemId, ?int $excludePeminjamanId = null): int
{
    $sql = "SELECT COALESCE(SUM(jumlah), 0) FROM peminjaman
            WHERE item_id = :item_id AND status IN ('pending', 'disetujui')";
    $params = ['item_id' => $itemId];
    if ($excludePeminjamanId !== null) {
        $sql .= ' AND id <> :id';
        $params['id'] = $excludePeminjamanId;
    }
    $stmt = $pdo->prepare($sql);
    $stmt->execute($params);
    return (int) $stmt->fetchColumn();
}

try {
    handle_options();
    $pdo = Database::connect();
    $method = api_method();
    $action = (string) ($_GET['action'] ?? body_value('action', 'list'));

    if ($action === 'list') {
        if ($method !== 'GET') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        $role = (string) $current['role'];
        $isAdmin = ($role === 'admin' || $role === 'laboran');

        $where = [];
        $params = [];
        if (!$isAdmin) {
            $where[] = 'p.user_id = :user_id';
            $params['user_id'] = (int) $current['id'];
        } else {
            $userId = trim((string) ($_GET['user_id'] ?? ''));
            if ($userId !== '' && ctype_digit($userId)) {
                $where[] = 'p.user_id = :user_id';
                $params['user_id'] = (int) $userId;
            }
        }

        $status = trim((string) ($_GET['status'] ?? ''));
        if ($status !== '') {
            $allowed = ['pending', 'disetujui', 'ditolak', 'dikembalikan', 'menunggu_kembali'];
            if (!in_array($status, $allowed, true)) {
                json_error('Filter status tidak valid.', 422);
            }
            if ($status === 'menunggu_kembali') {
                $where[] = "p.status = 'disetujui' AND pg.status = 'menunggu'";
            } else {
                $where[] = 'p.status = :status';
                $params['status'] = $status;
            }
        }

        $sql = peminjaman_select_sql();
        if ($where !== []) {
            $sql .= ' WHERE ' . implode(' AND ', $where);
        }
        $sql .= ' ORDER BY p.id DESC';

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $rows = array_map('normalize_peminjaman', $stmt->fetchAll());
        json_success(['peminjaman' => $rows, 'total' => count($rows)]);
    }

    if ($action === 'detail') {
        if ($method !== 'GET') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);
        assert_owner_or_admin($current, $row);
        json_success(normalize_peminjaman($row));
    }

    if ($action === 'create') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);

        $itemId = int_field('item_id', true, 0, 1);
        $jumlah = int_field('jumlah', true, 0, 1);
        $keperluan = str_field('keperluan', 255, true);
        $tglPinjam = parse_date_field('tanggal_pinjam', true);
        $tglKembali = parse_date_field('tanggal_kembali', true);

        if ($tglKembali < $tglPinjam) {
            json_error('Tanggal kembali tidak boleh sebelum tanggal pinjam.', 422);
        }

        $stmt = $pdo->prepare('SELECT id, nama_barang, stok FROM items WHERE id = :id');
        $stmt->execute(['id' => $itemId]);
        $item = $stmt->fetch();
        if ($item === false) {
            json_error('Barang tidak ditemukan.', 404);
        }

        $stok = (int) $item['stok'];
        $dipakai = active_borrowed_qty($pdo, $itemId);
        $tersedia = max(0, $stok - $dipakai);
        if ($jumlah > $tersedia) {
            json_error('Stok tidak mencukupi. Tersedia: ' . $tersedia . '.', 409);
        }

        $stmt = $pdo->prepare(
            'INSERT INTO peminjaman (user_id, item_id, jumlah, keperluan, tanggal_pinjam, tanggal_kembali, status, catatan)
             VALUES (:user_id, :item_id, :jumlah, :keperluan, :tanggal_pinjam, :tanggal_kembali, :status, :catatan)'
        );
        $stmt->execute([
            'user_id'         => (int) $current['id'],
            'item_id'         => $itemId,
            'jumlah'          => $jumlah,
            'keperluan'       => $keperluan,
            'tanggal_pinjam'  => $tglPinjam,
            'tanggal_kembali' => $tglKembali,
            'status'          => 'pending',
            'catatan'         => null,
        ]);
        $id = (int) $pdo->lastInsertId();

        log_activity(
            $pdo,
            (int) $current['id'],
            'Mengajukan peminjaman ' . $item['nama_barang'] . ' (' . $jumlah . ' pcs)'
        );

        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 201, 'Permintaan peminjaman berhasil dikirim.');
    }

    if ($action === 'cancel') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);
        assert_owner_or_admin($current, $row);

        if ((string) $row['status_db'] !== 'pending') {
            json_error('Hanya permintaan berstatus menunggu yang dapat dibatalkan.', 409);
        }

        $stmt = $pdo->prepare('DELETE FROM pengembalian WHERE peminjaman_id = :id');
        $stmt->execute(['id' => $id]);
        $stmt = $pdo->prepare('DELETE FROM peminjaman WHERE id = :id');
        $stmt->execute(['id' => $id]);

        log_activity($pdo, (int) $current['id'], 'Membatalkan permintaan ' . $row['barang']);
        json_success(['id' => $id], 200, 'Permintaan peminjaman dibatalkan.');
    }

    if ($action === 'approve') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo, ['admin', 'laboran']);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);

        if ((string) $row['status_db'] !== 'pending') {
            json_error('Hanya permintaan berstatus menunggu yang dapat disetujui.', 409);
        }

        $stmt = $pdo->prepare('SELECT stok FROM items WHERE id = :id');
        $stmt->execute(['id' => (int) $row['item_id']]);
        $stok = (int) $stmt->fetchColumn();
        $dipakai = active_borrowed_qty($pdo, (int) $row['item_id'], $id);
        $tersedia = max(0, $stok - $dipakai);
        if ((int) $row['jumlah'] > $tersedia) {
            json_error('Stok tidak mencukupi. Tersedia: ' . $tersedia . '.', 409);
        }

        $catatan = str_field('catatan', 1000, false, '');
        $stmt = $pdo->prepare("UPDATE peminjaman SET status = 'disetujui', catatan = :catatan WHERE id = :id");
        $stmt->execute(['catatan' => $catatan === '' ? null : $catatan, 'id' => $id]);

        log_activity($pdo, (int) $current['id'], 'Menyetujui peminjaman ' . $row['peminjam'] . ': ' . $row['barang']);
        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 200, 'Permintaan disetujui.');
    }

    if ($action === 'reject') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo, ['admin', 'laboran']);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);

        if ((string) $row['status_db'] !== 'pending') {
            json_error('Hanya permintaan berstatus menunggu yang dapat ditolak.', 409);
        }

        $catatan = str_field('catatan', 1000, false, '');
        $stmt = $pdo->prepare("UPDATE peminjaman SET status = 'ditolak', catatan = :catatan WHERE id = :id");
        $stmt->execute(['catatan' => $catatan === '' ? null : $catatan, 'id' => $id]);

        log_activity($pdo, (int) $current['id'], 'Menolak peminjaman ' . $row['peminjam'] . ': ' . $row['barang']);
        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 200, 'Permintaan ditolak.');
    }

    if ($action === 'request_return') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);
        assert_owner_or_admin($current, $row);

        if ((string) $row['status_db'] !== 'disetujui') {
            json_error('Pengembalian hanya dapat diajukan untuk barang yang sedang dipinjam.', 409);
        }
        if ((string) ($row['pengembalian_status'] ?? '') === 'menunggu') {
            json_error('Pengembalian untuk peminjaman ini sudah diajukan.', 409);
        }

        $stmt = $pdo->prepare(
            "INSERT INTO pengembalian (peminjaman_id, tanggal_pengembalian, status, catatan)
             VALUES (:peminjaman_id, :tanggal, 'menunggu', NULL)"
        );
        $stmt->execute([
            'peminjaman_id' => $id,
            'tanggal'       => gmdate('Y-m-d H:i:s'),
        ]);

        log_activity($pdo, (int) $current['id'], 'Mengajukan pengembalian ' . $row['barang']);
        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 200, 'Pengembalian diajukan, menunggu verifikasi admin.');
    }

    if ($action === 'approve_return') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo, ['admin', 'laboran']);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);

        if ((string) $row['status_db'] !== 'disetujui' || (string) ($row['pengembalian_status'] ?? '') !== 'menunggu') {
            json_error('Tidak ada pengajuan pengembalian yang menunggu untuk peminjaman ini.', 409);
        }

        $catatan = str_field('catatan', 1000, false, '');
        $stmt = $pdo->prepare(
            "UPDATE pengembalian SET status = 'disetujui', catatan = :catatan, tanggal_pengembalian = :tanggal
             WHERE id = :id"
        );
        $stmt->execute([
            'catatan' => $catatan === '' ? null : $catatan,
            'tanggal' => gmdate('Y-m-d H:i:s'),
            'id'      => (int) $row['pengembalian_id'],
        ]);
        $stmt = $pdo->prepare("UPDATE peminjaman SET status = 'dikembalikan' WHERE id = :id");
        $stmt->execute(['id' => $id]);

        log_activity($pdo, (int) $current['id'], 'Menyelesaikan pengembalian ' . $row['peminjam'] . ': ' . $row['barang']);
        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 200, 'Pengembalian selesai.');
    }

    if ($action === 'reject_return') {
        if ($method !== 'POST') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo, ['admin', 'laboran']);
        $id = request_id();
        $row = get_peminjaman_or_404($pdo, $id);

        if ((string) $row['status_db'] !== 'disetujui' || (string) ($row['pengembalian_status'] ?? '') !== 'menunggu') {
            json_error('Tidak ada pengajuan pengembalian yang menunggu untuk peminjaman ini.', 409);
        }

        $catatan = str_field('catatan', 1000, false, '');
        $stmt = $pdo->prepare(
            "UPDATE pengembalian SET status = 'ditolak', catatan = :catatan, tanggal_pengembalian = :tanggal
             WHERE id = :id"
        );
        $stmt->execute([
            'catatan' => $catatan === '' ? null : $catatan,
            'tanggal' => gmdate('Y-m-d H:i:s'),
            'id'      => (int) $row['pengembalian_id'],
        ]);
        // peminjaman tetap disetujui (masih dipinjam)

        log_activity($pdo, (int) $current['id'], 'Menolak pengembalian ' . $row['peminjam'] . ': ' . $row['barang']);
        json_success(normalize_peminjaman(get_peminjaman_or_404($pdo, $id)), 200, 'Pengembalian ditolak.');
    }

    if ($action === 'activity') {
        if ($method !== 'GET') {
            json_error('Metode ' . $method . ' tidak didukung.', 405);
        }
        $current = require_auth($pdo, ['admin', 'laboran']);

        $limit = int_field('limit', false, 100, 1);
        if ($limit > 200) {
            $limit = 200;
        }

        $stmt = $pdo->prepare(
            "SELECT a.id, a.user_id, u.nama AS pelaku, a.aktivitas, a.created_at
             FROM activity_logs a
             LEFT JOIN users u ON u.id = a.user_id
             WHERE a.aktivitas LIKE :p1
                OR a.aktivitas LIKE :p2
                OR a.aktivitas LIKE :p3
                OR a.aktivitas LIKE :p4
             ORDER BY a.id DESC
             LIMIT :limit"
        );
        $stmt->bindValue(':p1', '%peminjaman%', PDO::PARAM_STR);
        $stmt->bindValue(':p2', '%pengembalian%', PDO::PARAM_STR);
        $stmt->bindValue(':p3', '%Peminjaman%', PDO::PARAM_STR);
        $stmt->bindValue(':p4', '%Pengembalian%', PDO::PARAM_STR);
        $stmt->bindValue(':limit', $limit, PDO::PARAM_INT);
        $stmt->execute();
        $rows = $stmt->fetchAll();

        $out = array_map(static function (array $r): array {
            $text = (string) $r['aktivitas'];
            $lower = strtolower($text);
            $jenis = str_contains($lower, 'pengembalian') ? 'pengembalian' : 'peminjaman';
            return [
                'id'         => (int) $r['id'],
                'user_id'    => $r['user_id'] === null ? null : (int) $r['user_id'],
                'pelaku'     => (string) ($r['pelaku'] ?? 'Sistem'),
                'teks'       => $text,
                'jenis'      => $jenis,
                'created_at' => $r['created_at'],
            ];
        }, $rows);

        json_success(['aktivitas' => $out, 'total' => count($out)]);
    }

    json_error('Aksi "' . $action . '" tidak dikenal.', 404);
} catch (PDOException $e) {
    json_error('Kesalahan database: ' . $e->getMessage(), 500);
} catch (Throwable $e) {
    json_error('Terjadi kesalahan: ' . $e->getMessage(), 500);
}
