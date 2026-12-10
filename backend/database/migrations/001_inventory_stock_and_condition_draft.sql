-- DRAFT ONLY — review and approve before running against any database.
-- Target: the existing MariaDB/MySQL schema from lib/data/inventaris_lab.sql.
-- This migration does not create replacement/duplicate business tables.
--
-- IMPORTANT:
-- 1. Back up the database and verify the preflight results first.
-- 2. The legacy value 'rusak' does not identify whether an item is lightly
--    or severely damaged. Resolve that data mapping before applying the
--    condition ALTER below; this draft intentionally does not guess.
-- 3. DDL may implicitly commit in MySQL/MariaDB. Do not assume this entire
--    file can be rolled back as one transaction.
-- 4. After triggers are removed, the API must perform loan/return stock
--    changes with explicit transactions, row locks, and status validation.

-- -------------------------------------------------------------------------
-- PREFLIGHT (inspect results; these statements are read-only)
-- -------------------------------------------------------------------------
SELECT 'legacy condition values' AS check_name, kondisi, COUNT(*) AS row_count
FROM barang
GROUP BY kondisi;

SELECT 'legacy request statuses' AS check_name, status, COUNT(*) AS row_count
FROM permintaan
GROUP BY status;

-- The current trigger subtracts stock only for requests currently in
-- 'sedang_dipinjam'. This computes the quantities to add to legacy available
-- stock when deriving physical stock. Validate that this matches production
-- data and that historical rows accurately represent outstanding loans.
SELECT p.id AS permintaan_id, p.status, dp.barang_id, SUM(dp.jumlah) AS dipinjam
FROM permintaan AS p
JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
WHERE p.status = 'sedang_dipinjam'
GROUP BY p.id, p.status, dp.barang_id
ORDER BY dp.barang_id, p.id;

SELECT b.id, b.kode_barang, b.stok AS legacy_stok_tersedia,
       COALESCE(pinjam.jumlah_dipinjam, 0) AS jumlah_dipinjam,
       b.stok + COALESCE(pinjam.jumlah_dipinjam, 0) AS calon_stok_total
FROM barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_dipinjam
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id
ORDER BY b.id;

-- -------------------------------------------------------------------------
-- MIGRATION
-- -------------------------------------------------------------------------
-- The legacy `stok` column is treated as currently available stock because
-- the old triggers subtract on loan and add on completion. Existing active
-- loans are added back to obtain physical stock. Pending/approved requests
-- are not counted as borrowed because the legacy trigger did not subtract
-- them. If the deployed system used different semantics, stop and revise.

ALTER TABLE barang
  ADD COLUMN stok_total INT(10) UNSIGNED NULL
    COMMENT 'Seluruh unit fisik, termasuk unit yang sedang dipinjam' AFTER lokasi_id,
  ADD COLUMN stok_tersedia INT(10) UNSIGNED NULL
    COMMENT 'Unit yang saat ini dapat dipinjam' AFTER stok_total;

-- Remove legacy stock triggers before dropping the column they reference.
DROP TRIGGER IF EXISTS trg_kurangi_stok;
DROP TRIGGER IF EXISTS trg_kembalikan_stok;

UPDATE barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_dipinjam
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id
SET b.stok_tersedia = b.stok,
    b.stok_total = b.stok + COALESCE(pinjam.jumlah_dipinjam, 0);

ALTER TABLE barang
  MODIFY COLUMN stok_total INT(10) UNSIGNED NOT NULL DEFAULT 0
    COMMENT 'Seluruh unit fisik, termasuk unit yang sedang dipinjam',
  MODIFY COLUMN stok_tersedia INT(10) UNSIGNED NOT NULL DEFAULT 0
    COMMENT 'Unit yang saat ini dapat dipinjam',
  DROP COLUMN stok;

-- Resolve the legacy 'rusak' rows manually before running this ALTER.
-- First export/review: SELECT id, kode_barang, nama_barang, kondisi
--                      FROM barang WHERE kondisi = 'rusak';
-- Widen temporarily so reviewed rows can be updated without data truncation.
ALTER TABLE barang
  MODIFY COLUMN kondisi ENUM(
    'bagus', 'rusak', 'Baik', 'Rusak Ringan', 'Rusak Berat'
  ) NOT NULL DEFAULT 'Baik';

UPDATE barang SET kondisi = 'Baik' WHERE kondisi = 'bagus';
-- Then update each reviewed legacy 'rusak' row explicitly, for example:
-- UPDATE barang SET kondisi = 'Rusak Ringan' WHERE id IN (...reviewed IDs...);
-- UPDATE barang SET kondisi = 'Rusak Berat' WHERE id IN (...reviewed IDs...);
-- Confirm no legacy values remain before proceeding:
-- SELECT id, kode_barang, kondisi FROM barang
-- WHERE kondisi IN ('bagus', 'rusak');
-- Do not run the final ALTER while any legacy value remains.
ALTER TABLE barang
  MODIFY COLUMN kondisi ENUM('Baik', 'Rusak Ringan', 'Rusak Berat')
    NOT NULL DEFAULT 'Baik';

-- A category referenced by any item is protected from deletion. InnoDB's
-- default RESTRICT/NO ACTION behavior already blocks deletion; make it
-- explicit by recreating the existing FK with ON DELETE RESTRICT.
ALTER TABLE barang
  DROP FOREIGN KEY fk_barang_kategori,
  ADD CONSTRAINT fk_barang_kategori
    FOREIGN KEY (kategori_id) REFERENCES kategori (id)
    ON DELETE RESTRICT ON UPDATE CASCADE;

-- No replacement stock trigger is installed: the API owns the complete
-- transaction and must lock barang rows, validate available quantity and
-- request status, then update status + stock atomically.

-- Rebuild the existing view with the new column names and condition values.
CREATE OR REPLACE VIEW v_stok_barang AS
SELECT b.id,
       b.kode_barang,
       b.nama_barang,
       k.nama_kategori,
       l.nama_lokasi,
       b.stok_total,
       b.stok_tersedia,
       b.satuan,
       b.kondisi,
       b.stok_minimum,
       CASE
         WHEN b.stok_tersedia <= b.stok_minimum THEN 'stok_rendah'
         ELSE 'aman'
       END AS status_stok
FROM barang AS b
JOIN kategori AS k ON k.id = b.kategori_id
JOIN lokasi AS l ON l.id = b.lokasi_id;

-- -------------------------------------------------------------------------
-- POST-MIGRATION CHECKS
-- -------------------------------------------------------------------------
SELECT id, kode_barang, stok_total, stok_tersedia,
       (stok_total - stok_tersedia) AS sedang_dipinjam
FROM barang
ORDER BY id;

SELECT k.id, k.nama_kategori,
       COALESCE(SUM(b.stok_total), 0) AS total_stok_fisik
FROM kategori AS k
LEFT JOIN barang AS b ON b.kategori_id = k.id
GROUP BY k.id, k.nama_kategori
ORDER BY k.nama_kategori;

-- Example initial data already present in both the SQL dump and SQLite seed:
-- The following INSERT form is provided for a fresh database only. Do not
-- execute it on a database that already contains these names/IDs.
--
-- INSERT INTO kategori (id, nama_kategori, deskripsi) VALUES
-- (1, 'IoT (Internet of Things)', 'Perangkat dan komponen untuk proyek IoT'),
-- (2, 'Jaringan/Networking', 'Kabel, switch, router, dan perangkat jaringan'),
-- (3, 'Hardware/Elektronik', 'Komponen elektronik umum: resistor, kapasitor, IC, dsb.'),
-- (4, 'Robotika', 'Kit robot, motor servo, sensor, dan aktuator'),
-- (5, 'ATK Lab', 'Alat tulis dan perlengkapan administrasi laboratorium');
--
-- INSERT INTO lokasi (id, nama_lokasi, keterangan) VALUES
-- (1, 'Lab Komputer 1', 'Ruang laboratorium komputer lantai 1'),
-- (2, 'Lab Komputer 2', 'Ruang laboratorium komputer lantai 2'),
-- (3, 'Lemari Kit IoT', 'Lemari khusus penyimpanan kit dan modul IoT'),
-- (4, 'Rak Komponen', 'Rak berisi komponen elektronik terklasifikasi'),
-- (5, 'Ruang Aslab/Teknisi', 'Ruang penyimpanan alat khusus aslab dan teknisi');
