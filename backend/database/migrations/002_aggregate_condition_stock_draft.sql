-- DESIGN DRAFT ONLY — DO NOT EXECUTE.
-- Replaces the earlier proposal in 001_inventory_stock_and_condition_draft.sql.
-- No SQL in this draft has been run against any database.
--
-- Target: existing MariaDB/MySQL SIMLAB schema from
-- lib/data/inventaris_lab.sql. Business tables remain:
-- kategori, barang, lokasi, users, permintaan, detail_permintaan.
--
-- FINAL barang quantity design:
--   jumlah_baik, jumlah_rusak_ringan, jumlah_rusak_berat
-- Physical total is derived as the sum of all three.
-- Available quantity is derived as jumlah_baik minus active loan details.
-- Borrowed units remain part of jumlah_baik and physical total.
-- Damaged units are physical inventory but never available to loan.
--
-- IMPORTANT OPERATIONAL NOTES:
-- * Back up and test on a restored copy first.
-- * Use a maintenance window/write freeze for the legacy application.
-- * MySQL/MariaDB DDL can implicitly commit. Do not treat this file as one
--   rollback-capable transaction.
-- * This is a reviewable design, not a ready-to-run migration. The manual
--   mapping and operator gates below must be implemented and approved.

-- =========================================================================
-- 0. BACKUP, CUTOVER, AND VERSIONING PLAN
-- =========================================================================
-- Before migration:
--   a. Record server version, SQL mode, table engines, charset/collation,
--      SHOW CREATE TABLE for all six tables, SHOW CREATE VIEW for both views,
--      SHOW TRIGGERS, SHOW INDEX FROM barang, and SHOW CREATE PROCEDURE if any.
--   b. Take a consistent database backup (e.g. mariadb-dump with
--      --single-transaction for InnoDB), verify it can be restored, and retain
--      a pre-migration copy. A filesystem snapshot/maintenance lock may also
--      be needed for non-InnoDB objects or concurrent DDL.
--   c. Stop writes from all old clients. Drain in-flight loan/return actions.
--   d. Run preflight and manual mapping on a restored copy, reconcile totals,
--      validate queries and API behavior, then schedule the production window.
--   e. Deploy application/API compatible with the new schema only after DDL
--      and postflight succeed; do not allow old and new writers concurrently.
--
-- Versioning:
--   Use the project's migration runner/table (if one exists) to record this
--   migration only after all postflight checks pass. Otherwise introduce a
--   standard schema_migrations(version PRIMARY KEY, applied_at) table through
--   the migration framework, not as an ad-hoc retry marker in this script.
--   Runner must refuse to apply version 002 twice and verify required source
--   columns/version before starting. A marker alone does not make partial DDL
--   safe: after a failed run, inspect actual schema and resume/recover from
--   backup according to a documented operator procedure.

-- =========================================================================
-- 1. READ-ONLY PREFLIGHT: verify schema and source data
-- =========================================================================
-- Compare these results to the expected legacy dump before proceeding.
SHOW CREATE TABLE barang;
SHOW CREATE TABLE permintaan;
SHOW CREATE TABLE detail_permintaan;
SHOW CREATE TABLE kategori;
SHOW CREATE VIEW v_stok_barang;
SHOW CREATE VIEW v_riwayat_sirkulasi;
SHOW TRIGGERS;
SHOW INDEX FROM barang;

-- Check legacy values and identify each item's source condition and stock.
SELECT id, kode_barang, nama_barang, stok, kondisi, kategori_id, lokasi_id
FROM barang
ORDER BY id;

SELECT kondisi, COUNT(*) AS jumlah_barang, SUM(stok) AS total_stok_tersedia_lama
FROM barang
GROUP BY kondisi;

SELECT status, COUNT(*) AS jumlah_permintaan
FROM permintaan
GROUP BY status;

-- Legacy trigger semantics: only currently 'sedang_dipinjam' requests had
-- stock subtracted by the old trigger. 'selesai' should already have been
-- added back; menunggu/disetujui/ditolak were not subtracted by that trigger.
-- This query yields a single aggregate per barang_id; detail_permintaan has
-- UNIQUE(permintaan_id, barang_id), and grouping prevents join fan-out.
SELECT b.id AS barang_id,
       b.kode_barang,
       b.stok AS stok_tersedia_lama,
       b.kondisi AS kondisi_lama,
       COALESCE(pinjam.jumlah_aktif, 0) AS jumlah_pinjam_aktif,
       b.stok + COALESCE(pinjam.jumlah_aktif, 0) AS estimasi_fisik_dari_legacy
FROM barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_aktif
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id
ORDER BY b.id;

-- Reconciliation limitation:
-- The old schema has no independent per-item physical-count column. Therefore
-- `stok + active loans` is an estimate based on old trigger behavior, not
-- proof of the real-world physical count. Require a verified physical count
-- (or another independently trusted source) for every item before migration.
-- If verified count differs from the estimate, STOP and investigate; do not
-- silently pick either value.

-- =========================================================================
-- 2. MANUAL MAPPING GATE — prepare outside source tables
-- =========================================================================
-- Operator-maintained staging data (workbook or migration-runner staging
-- table on a restored/test database) must contain one row per barang.id:
--
--   barang_id                 (must map to exactly one existing barang)
--   verified_fisik            (independently verified total unit count)
--   map_jumlah_baik
--   map_jumlah_rusak_ringan
--   map_jumlah_rusak_berat
--   reviewed_by, reviewed_at, evidence/reference
--
-- Mandatory validation for every item:
--   * exactly one mapping row exists; no unknown/duplicate barang_id;
--   * all quantities are nonnegative integers;
--   * map_jumlah_baik + map_jumlah_rusak_ringan
--       + map_jumlah_rusak_berat = verified_fisik;
--   * verified_fisik equals the independently verified physical count;
--   * verified_fisik equals legacy `stok` + currently active loan quantity.
--     Any mismatch blocks migration until reconciled and documented.
--   * map_jumlah_baik >= currently active loan quantity, because outstanding
--     borrowed units are defined as part of jumlah_baik. If an active loan's
--     condition is known damaged, resolve its status/return before cutover.
--   * For kondisi lama='bagus', do not silently assume every aggregated unit
--     is still baik: require review/count and explicit mapping.
--   * For kondisi lama='rusak', require explicit counts of baik, rusak ringan,
--     and rusak berat. The old enum cannot identify severity or mixed counts.
--
-- The checks above must complete before any UPDATE/ALTER against source data.
-- If one item is unmapped, totals do not reconcile, or source schema differs,
-- abort with no source-data changes.
--
-- A production implementation should use a migration runner that loads the
-- reviewed mapping into a staging table, validates all conditions, and only
-- then begins the write/cutover phase. Do not place guessed example mapping
-- rows into this file.

-- =========================================================================
-- 3. CUTOVER DDL/DML ORDER (design outline; operator-reviewed execution)
-- =========================================================================
-- A. Confirm write freeze and all mapping/reconciliation gates passed.
-- B. Capture exact existing FK/index/view/trigger definitions from preflight.
--    Expected legacy names from the dump include:
--      fk_barang_kategori, fk_barang_lokasi
--      idx_kondisi, idx_stok_min, fk_barang_kategori, fk_barang_lokasi
--      trg_kurangi_stok, trg_kembalikan_stok
--    Do not assume names/definitions match; stop if they differ.
--
-- C. Remove or replace dependent views BEFORE dropping/renaming `stok` or
--    `kondisi`. v_stok_barang currently references both columns. Preserve
--    v_riwayat_sirkulasi unless inspection shows it depends on changed columns.
--    Save original CREATE VIEW definitions for recovery.
--
-- D. Drop legacy stock triggers before changing their referenced `stok`
--    column. Do not install replacement stock triggers. Loan and return
--    transitions will be owned by application/API transactions.
--
-- E. Inspect indexes. Drop `idx_stok_min` before dropping `stok`, then create
--    an availability-oriented index only if query plans justify it. Retain
--    the category/location FK indexes and unique kode_barang index. Retain
--    `idx_kondisi` only if useful; the old condition index is not necessarily
--    optimal for the new three quantity columns.
--
-- F. Add nullable aggregate columns first:
--      jumlah_baik INT UNSIGNED NULL
--      jumlah_rusak_ringan INT UNSIGNED NULL
--      jumlah_rusak_berat INT UNSIGNED NULL
--    Populate them from the validated per-barang mapping. Keep the old `stok`
--    and `kondisi` until post-population checks pass. Do not store total or
--    available stock as manually-maintained columns.
--
-- G. Validate per-row sum equals verified_fisik, and active loan quantity is
--    <= jumlah_baik. Validate category sums and no NULL/negative values.
--    If any check fails, stop before dropping source columns.
--
-- H. Make the new quantity columns NOT NULL DEFAULT 0 after checks. Then
--    remove old `stok` and `kondisi`; rebuild indexes as approved.
--
-- I. Recreate v_stok_barang to expose derived physical/available quantities
--    (query in section 4). Use a deployable DEFINER/SQL SECURITY choice; do
--    not blindly carry a development `root`@`localhost` definer to production.
--
-- J. Recreate/verify FK definitions. Category deletion must remain RESTRICT;
--    do not cascade-delete barang. Confirm fk_barang_kategori, fk_barang_lokasi,
--    fk_detail_barang, fk_detail_permintaan, fk_permintaan_user remain valid.
--    Keep existing primary, unique, and useful lookup indexes.
--
-- K. Run postflight checks, deploy compatible API, then record migration
--    version. If a step fails after DDL implicit commit, keep writes frozen,
--    inspect actual schema and recover forward or restore the verified backup.

-- =========================================================================
-- 4. FINAL QUERY DESIGN
-- =========================================================================
-- Active loan definition for this schema: permintaan.status='sedang_dipinjam'.
-- The old schema does not represent partial returns or return approval as a
-- separate persisted quantity/status. Do not infer partial-return support.

-- Per-item physical total and available-to-loan quantity.
SELECT b.id,
       b.kode_barang,
       b.nama_barang,
       b.jumlah_baik,
       b.jumlah_rusak_ringan,
       b.jumlah_rusak_berat,
       (b.jumlah_baik + b.jumlah_rusak_ringan + b.jumlah_rusak_berat)
         AS stok_total_fisik,
       COALESCE(pinjam.jumlah_aktif, 0) AS stok_dipinjam,
       (CAST(b.jumlah_baik AS SIGNED)
         - CAST(COALESCE(pinjam.jumlah_aktif, 0) AS SIGNED)) AS stok_tersedia
FROM barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_aktif
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id;

-- Category physical total includes good and damaged units, whether loaned or
-- available. A LEFT JOIN retains empty categories.
SELECT k.id,
       k.nama_kategori,
       COALESCE(
         SUM(b.jumlah_baik + b.jumlah_rusak_ringan + b.jumlah_rusak_berat),
         0
       ) AS total_stok_fisik
FROM kategori AS k
LEFT JOIN barang AS b ON b.kategori_id = k.id
GROUP BY k.id, k.nama_kategori
ORDER BY k.nama_kategori;

-- =========================================================================
-- 5. TRANSACTION DESIGN FOR FUTURE API (not implemented here)
-- =========================================================================
-- Approve loan:
--   BEGIN;
--   Lock request and affected barang rows with SELECT ... FOR UPDATE;
--   verify request is in the expected pending/approved state and has not
--   already been processed;
--   calculate available = jumlah_baik - SUM(active loan details);
--   reject if available < requested quantity;
--   transition request to sedang_dipinjam exactly once;
--   COMMIT.
--   No quantity column is decremented: active loan details reduce derived
--   availability, while all borrowed units remain in jumlah_baik/physical.
--   Use a unique/idempotency guard for repeated approval requests.
--
-- Full return:
--   BEGIN; lock request + detail + barang rows; require active loan status;
--   record/validate returned quantities and per-condition outcome;
--   for good units, retain jumlah_baik; for damaged units, decrement
--   jumlah_baik and increment the matching damaged aggregate;
--   transition/complete request exactly once; COMMIT.
--
-- Partial return is NOT represented by current schema: status on one
-- permintaan is request-level and detail_permintaan has only original jumlah.
-- Before supporting it, design persisted returned quantities and a return
-- event/history (possibly a new return table or carefully constrained return
-- detail structure). Do not mark the whole request selesai after a partial
-- return, or use status alone to calculate remaining active quantities.
--
-- A returned unit's condition must be explicitly captured at return time.
-- Repeated/duplicate return processing must be rejected/idempotent before
-- applying aggregate changes; otherwise damaged quantities could be counted
-- twice. All status, return quantities, and aggregate condition changes must
-- commit or roll back together in one MySQL transaction.

-- =========================================================================
-- 6. POSTFLIGHT ASSERTIONS (must be run after reviewed implementation)
-- =========================================================================
-- Verify:
--   * no NULL/negative quantities;
--   * active loan quantity <= jumlah_baik for each barang;
--   * derived available >= 0;
--   * derived physical totals match verified migration mapping;
--   * category totals match sum of all three aggregate columns;
--   * expected FKs/indexes/views exist and old stock triggers are absent;
--   * migration version is recorded exactly once.
