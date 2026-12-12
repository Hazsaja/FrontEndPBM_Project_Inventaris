-- REVIEW DRAFT ONLY — DO NOT EXECUTE.
-- Supersedes 002_aggregate_condition_stock_draft.sql for review; 002 is kept
-- unchanged as a reference. No SQL in this file has been run.
--
-- Target legacy business tables (retain; do not duplicate):
-- kategori, barang, lokasi, users, permintaan, detail_permintaan.
--
-- Proposed barang aggregates:
--   jumlah_baik, jumlah_rusak_ringan, jumlah_rusak_berat
-- Physical total = sum of all three; borrowed units remain in jumlah_baik.
-- Available = jumlah_baik - active loan detail quantity.
-- Damaged quantities count as physical inventory but cannot be borrowed.
--
-- This document is a reviewed migration plan, not a ready-to-run script.
-- DDL can implicitly commit in MySQL/MariaDB; a multi-step migration is not
-- guaranteed to roll back atomically.

-- =========================================================================
-- 0. SAFETY, BACKUP, AND CUTOVER
-- =========================================================================
-- Before any production change:
-- 1. Record exact server/version, SQL_MODE, charset/collation, engine, table
--    definitions, indexes, FK definitions, views, triggers, and routines.
-- 2. Take a consistent backup and prove it can be restored to an isolated DB.
--    For InnoDB, use a consistent transaction-aware dump; coordinate other
--    engines/objects separately.
-- 3. Test the complete migration and restore procedure against that copy.
-- 4. Freeze writes from all legacy clients, drain in-flight loan/return work,
--    run preflight + mapping gates, then perform the reviewed cutover.
-- 5. Deploy a schema-compatible API/client only after postflight passes.
--    Never run legacy and new stock writers concurrently.
-- 6. Record the version in the project's migration runner/table only after
--    postflight succeeds. Runner must reject duplicate version application
--    and verify expected source schema. A version marker does not repair a
--    partial failure; inspect schema and recover forward or restore backup.
--
-- DDL in MySQL/MariaDB may implicitly commit. Keep writes frozen during
-- cutover; on failure, do not assume ROLLBACK restores prior DDL.

-- =========================================================================
-- 1. READ-ONLY PREFLIGHT: all six tables and database objects
-- =========================================================================
-- Capture definitions for ALL existing business tables:
SHOW CREATE TABLE kategori;
SHOW CREATE TABLE barang;
SHOW CREATE TABLE lokasi;
SHOW CREATE TABLE users;
SHOW CREATE TABLE permintaan;
SHOW CREATE TABLE detail_permintaan;

-- Capture both known views and all triggers (including trigger timing/event).
SHOW CREATE VIEW v_stok_barang;
SHOW CREATE VIEW v_riwayat_sirkulasi;
SHOW TRIGGERS;

-- Capture indexes on every table. SHOW CREATE TABLE also includes keys, but
-- this explicit inventory makes names/columns/uniqueness easy to compare.
SHOW INDEX FROM kategori;
SHOW INDEX FROM barang;
SHOW INDEX FROM lokasi;
SHOW INDEX FROM users;
SHOW INDEX FROM permintaan;
SHOW INDEX FROM detail_permintaan;

-- Inventory foreign keys and referential actions from the server itself.
SELECT kcu.TABLE_NAME, kcu.CONSTRAINT_NAME, kcu.COLUMN_NAME,
       kcu.REFERENCED_TABLE_NAME, kcu.REFERENCED_COLUMN_NAME,
       rc.UPDATE_RULE, rc.DELETE_RULE
FROM information_schema.KEY_COLUMN_USAGE AS kcu
JOIN information_schema.REFERENTIAL_CONSTRAINTS AS rc
  ON rc.CONSTRAINT_SCHEMA = kcu.CONSTRAINT_SCHEMA
 AND rc.CONSTRAINT_NAME = kcu.CONSTRAINT_NAME
 AND rc.TABLE_NAME = kcu.TABLE_NAME
WHERE kcu.CONSTRAINT_SCHEMA = DATABASE()
  AND kcu.REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY kcu.TABLE_NAME, kcu.CONSTRAINT_NAME, kcu.ORDINAL_POSITION;

-- Inventory engines and column types/nullability/defaults. Compare against
-- the expected source definitions; stop if actual schema differs.
SELECT t.TABLE_NAME, t.ENGINE, t.TABLE_COLLATION, c.ORDINAL_POSITION,
       c.COLUMN_NAME, c.COLUMN_TYPE, c.IS_NULLABLE, c.COLUMN_DEFAULT,
       c.EXTRA, c.COLUMN_COMMENT
FROM information_schema.TABLES AS t
JOIN information_schema.COLUMNS AS c
  ON c.TABLE_SCHEMA = t.TABLE_SCHEMA AND c.TABLE_NAME = t.TABLE_NAME
WHERE t.TABLE_SCHEMA = DATABASE()
  AND t.TABLE_NAME IN
      ('kategori', 'barang', 'lokasi', 'users', 'permintaan', 'detail_permintaan')
ORDER BY t.TABLE_NAME, c.ORDINAL_POSITION;

-- Expected legacy FK names from the supplied dump (verify actual names):
-- fk_barang_kategori, fk_barang_lokasi, fk_detail_barang,
-- fk_detail_permintaan, fk_permintaan_user.
-- Expected barang indexes include PRIMARY, UNIQUE kode_barang,
-- fk_barang_kategori, fk_barang_lokasi, idx_kondisi, idx_stok_min.
-- Expected stock triggers: trg_kurangi_stok, trg_kembalikan_stok.
-- Expected views: v_stok_barang, v_riwayat_sirkulasi.
-- Stop for manual review if names, definitions, engines, or column types vary.

-- Inspect source quantities, old conditions, and request status distribution.
SELECT id, kode_barang, nama_barang, stok, kondisi, kategori_id, lokasi_id
FROM barang
ORDER BY id;

SELECT kondisi, COUNT(*) AS jumlah_barang, SUM(stok) AS stok_lama
FROM barang
GROUP BY kondisi;

SELECT status, COUNT(*) AS jumlah_permintaan
FROM permintaan
GROUP BY status;

-- Under the legacy triggers, currently active loans are requests currently
-- at status sedang_dipinjam. Completed requests should already have been
-- returned to old `stok`; other statuses were not subtracted by those
-- triggers. This is an estimate, not an independent physical inventory.
SELECT b.id AS barang_id, b.kode_barang, b.stok AS stok_tersedia_lama,
       b.kondisi AS kondisi_lama,
       COALESCE(pinjam.jumlah_aktif, 0) AS jumlah_pinjam_aktif,
       b.stok + COALESCE(pinjam.jumlah_aktif, 0) AS estimasi_fisik
FROM barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_aktif
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id
ORDER BY b.id;

-- The old schema has no independently stored physical count. Require a
-- verified physical count or another trusted independent source. If it
-- differs from old stok + active loans, investigate and reconcile before
-- migration. Do not silently accept the estimate.

-- =========================================================================
-- 2. CONDITION MAPPING STAGING DESIGN (separate from production tables)
-- =========================================================================
-- Create/use this staging table ONLY in a dedicated migration staging
-- database/schema or isolated restored copy, never as a write to production
-- business tables. It is not a duplicate SIMLAB business table.
--
-- No FK to production barang is intentional: it allows validation to detect
-- unknown/stale barang_id values without coupling staging writes to production
-- or changing production data. Validate IDs with an anti-join before cutover.
-- PRIMARY KEY (barang_id) rejects duplicate mappings by construction.
--
-- Proposed staging DDL (review target server CHECK support before use):
--
-- CREATE TABLE migration_003_barang_condition_map (
--   barang_id INT UNSIGNED NOT NULL,
--   verified_fisik INT UNSIGNED NOT NULL,
--   map_jumlah_baik INT UNSIGNED NOT NULL,
--   map_jumlah_rusak_ringan INT UNSIGNED NOT NULL,
--   map_jumlah_rusak_berat INT UNSIGNED NOT NULL,
--   reviewed_by VARCHAR(100) NOT NULL,
--   reviewed_at DATETIME NOT NULL,
--   evidence TEXT NOT NULL,
--   PRIMARY KEY (barang_id),
--   CONSTRAINT chk_m003_map_sum CHECK (
--     verified_fisik =
--       map_jumlah_baik + map_jumlah_rusak_ringan + map_jumlah_rusak_berat
--   )
-- ) ENGINE=InnoDB;
--
-- UNSIGNED columns prohibit negative quantities. The primary key prevents
-- duplicate mapping rows. CHECK validates per-row total where enforced.
-- reviewed_by/reviewed_at/evidence record the explicit human review trail.
-- No fabricated mapping rows belong in the migration file.
--
-- Mapping gate, before any production UPDATE/ALTER:
-- a. There must be exactly one staging row per production barang.id.
-- b. Reject missing mapping rows, duplicate IDs, and staging IDs not found in
--    production barang (left/right anti-join checks).
-- c. All mapped counts must be complete and nonnegative.
-- d. Sum of the three mapped condition quantities must equal verified_fisik.
-- e. verified_fisik must match independently verified physical inventory and
--    reconcile with legacy stok + active loans. Any discrepancy blocks cutover
--    until resolved and documented.
-- f. map_jumlah_baik must be >= active loan quantity; outstanding borrowed
--    units are treated as good units. Resolve exceptions before cutover.
-- g. `bagus` is not accepted as proof every aggregate unit remains good;
--    `rusak` gives no severity or mixed-condition counts. Explicitly review
--    every item, and record counts for all three conditions.
-- h. The mapping must have reviewer and evidence for every row.
--
-- Validation SQL outline (run against staging copy before production writes):
-- Missing production mappings:
--   SELECT b.id FROM production.barang b
--   LEFT JOIN staging.migration_003_barang_condition_map m
--     ON m.barang_id=b.id WHERE m.barang_id IS NULL;
-- Unknown staging mappings:
--   SELECT m.barang_id FROM staging.migration_003_barang_condition_map m
--   LEFT JOIN production.barang b ON b.id=m.barang_id WHERE b.id IS NULL;
-- Per-item reconciliation and active-loan bound:
--   compare m.verified_fisik to b.stok + active loan aggregate, and require
--   m.map_jumlah_baik >= active loan aggregate.
-- All checks must return zero discrepancies. If any check fails, STOP before
-- changing production source rows or dropping legacy columns.

-- =========================================================================
-- 3. CHECK CONSTRAINT AND APPLICATION VALIDATION
-- =========================================================================
-- Proposed new barang quantity columns are INT UNSIGNED NOT NULL. UNSIGNED
-- disallows negative values. Where CHECK is enforced, also add:
--
-- CHECK (jumlah_baik >= 0),
-- CHECK (jumlah_rusak_ringan >= 0),
-- CHECK (jumlah_rusak_berat >= 0)
--
-- These checks are redundant with UNSIGNED but document/defend the invariant.
-- Derived available quantity is not stored. It must satisfy:
--   jumlah_baik - active_loan_sum >= 0
-- and active_loan_sum <= jumlah_baik for every barang.
-- A normal row CHECK cannot query detail_permintaan/permintaan, so this
-- cross-table invariant requires transaction-safe service/API validation and
-- postflight queries. PHP validation remains mandatory even with DB checks.
--
-- Compatibility:
-- * MySQL before 8.0.16 parses but does not enforce CHECK constraints.
-- * MySQL 8.0.16+ enforces CHECK constraints.
-- * MariaDB support/enforcement depends on version; supported modern releases
--   enforce CHECK (e.g. the dump's MariaDB 10.4 family), but verify exact
--   server behavior with a disposable test schema before relying on it.
-- * Confirm CHECK enforcement and SQL mode on the actual target. Keep PHP
--   validation and UNSIGNED types regardless.

-- =========================================================================
-- 4. MIGRATION ORDER (outline; not executable as-is)
-- =========================================================================
-- 1. Freeze legacy writes, verify backup, source definitions, mapping and
--    reconciliation. Confirm all six tables are InnoDB before relying on
--    transactional DML behavior.
-- 2. Save exact original view/FK/index/trigger definitions.
-- 3. Remove or replace v_stok_barang BEFORE changing/dropping `stok` or
--    `kondisi`; it currently references those columns. Preserve
--    v_riwayat_sirkulasi unless inspection shows a dependency.
-- 4. Drop legacy triggers trg_kurangi_stok and trg_kembalikan_stok before
--    dropping `stok`; they update that legacy column. Do not add stock
--    triggers in the new design.
-- 5. Drop idx_stok_min before dropping `stok`. Inspect/recreate useful indexes
--    after column changes. Preserve PRIMARY, unique kode_barang, FK-supporting
--    indexes for kategori_id/lokasi_id and all other valid indexes/FKs.
-- 6. Add the three aggregate columns as nullable. Populate them only from the
--    fully validated staging mapping. Keep old stok/kondisi until validation
--    of every mapped row and category total succeeds.
-- 7. Add NOT NULL/UNSIGNED and supported CHECK constraints. Verify all sums,
--    available quantities, active-loan bounds, FK validity, and counts.
-- 8. Only then drop legacy stok/kondisi; recreate approved indexes, explicit
--    category ON DELETE RESTRICT FK if needed, and v_stok_barang.
-- 9. Run postflight; deploy API/client; record migration version after
--    successful verification. On partial DDL failure keep writes frozen and
--    recover forward or restore the tested backup.
--
-- Check actual FK names and definitions before DROP/ADD. Expected names from
-- supplied dump: fk_barang_kategori, fk_barang_lokasi, fk_detail_barang,
-- fk_detail_permintaan, fk_permintaan_user. Category deletion remains
-- RESTRICT; never cascade-delete barang.

-- =========================================================================
-- 5. DERIVED QUERY DESIGNS
-- =========================================================================
-- Per-item physical total and available count. CAST to signed avoids
-- unsigned subtraction wrapping; a negative result is an invariant failure
-- that must be surfaced, not clamped silently.
SELECT b.id, b.kode_barang, b.nama_barang,
       b.jumlah_baik, b.jumlah_rusak_ringan, b.jumlah_rusak_berat,
       (b.jumlah_baik + b.jumlah_rusak_ringan + b.jumlah_rusak_berat)
         AS stok_total_fisik,
       COALESCE(pinjam.jumlah_aktif, 0) AS stok_dipinjam,
       (CAST(b.jumlah_baik AS SIGNED)
          - CAST(COALESCE(pinjam.jumlah_aktif, 0) AS SIGNED))
         AS stok_tersedia
FROM barang AS b
LEFT JOIN (
  SELECT dp.barang_id, SUM(dp.jumlah) AS jumlah_aktif
  FROM permintaan AS p
  JOIN detail_permintaan AS dp ON dp.permintaan_id = p.id
  WHERE p.status = 'sedang_dipinjam'
  GROUP BY dp.barang_id
) AS pinjam ON pinjam.barang_id = b.id;

-- Category total counts all physical units, good and damaged, whether
-- currently available or on loan.
SELECT k.id, k.nama_kategori,
       COALESCE(
         SUM(b.jumlah_baik + b.jumlah_rusak_ringan + b.jumlah_rusak_berat),
         0
       ) AS total_stok_fisik
FROM kategori AS k
LEFT JOIN barang AS b ON b.kategori_id = k.id
GROUP BY k.id, k.nama_kategori
ORDER BY k.nama_kategori;

-- =========================================================================
-- 6. FULL-RETURN-ONLY TRANSACTION DESIGN (future API; no partial return)
-- =========================================================================
-- Approval:
--   BEGIN;
--   lock the request and affected barang rows (SELECT ... FOR UPDATE);
--   require the expected pending state and reject already-processed requests;
--   compute available = jumlah_baik - active loan details;
--   reject if available < requested; set status to sedang_dipinjam exactly
--   once; COMMIT.
--   Do not decrement physical or good quantity at loan time. Active details
--   reduce derived availability. Locking affected barang serializes approvals
--   of different requests competing for the same stock.
--
-- Full return only:
--   BEGIN; lock request, details, and affected barang rows;
--   require request.status=sedang_dipinjam; reject any other status so a
--   completed return cannot be applied twice;
--   require all outstanding quantities in the request to be returned in full;
--   receive explicit per-item counts by outcome:
--       returned_baik + returned_rusak_ringan + returned_rusak_berat
--       = original outstanding quantity for that item;
--   keep returned_baik in jumlah_baik; subtract damaged counts from
--   jumlah_baik and add them to the matching damaged aggregate;
--   set request status=selesai and return date in the SAME transaction;
--   COMMIT. Any validation/update failure rolls back every change.
--
-- No partial return: reject a return unless all outstanding items/quantities
-- are accounted for. Persisting a return event or per-condition return
-- breakdown is a future schema/API design decision; current legacy tables do
-- not record it. At minimum the request status transition is the one-time
-- guard. If durable return audit/idempotency keys are required, design that
-- separately before implementation. Do not treat retries as new returns.

-- =========================================================================
-- 7. REQUIRED TEST SCENARIOS
-- =========================================================================
-- Run against an isolated restored copy with controlled fixtures; these are
-- behavioral cases, not fabricated production mapping rows.
--
-- T1 All good: total physical = jumlah_baik; available = jumlah_baik minus
--    active loans; no damaged units are borrowable.
-- T2 Mixed conditions: total includes all three aggregates; availability
--    uses only jumlah_baik minus active loans.
-- T3 Active loan: approval does not change physical/good quantity; derived
--    available falls by the loan detail quantity.
-- T4 Full return, all good: status changes once; returned units remain good;
--    derived availability increases by returned quantity; total unchanged.
-- T5 Full return, damaged light: move that quantity from jumlah_baik to
--    jumlah_rusak_ringan; total unchanged; damaged units unavailable.
-- T6 Full return, damaged heavy: move that quantity from jumlah_baik to
--    jumlah_rusak_berat; total unchanged; damaged units unavailable.
-- T7 Excess approval: request greater than derived available is rejected;
--    status and all quantities remain unchanged.
-- T8 Duplicate return: first full return commits; retry sees status != active
--    and is rejected/idempotently reports already processed; aggregates do
--    not change a second time.
-- T9 Missing mapping: one or more barang rows lack a staging row; gate fails
--    before production source data is changed.
-- T10 Mapping sum mismatch: mapped condition counts differ from verified
--     physical count; CHECK/preflight gate fails before cutover.
--
-- Also test concurrent approvals against the same barang, rollback on
-- failure mid-return, stale/unknown staging IDs, unsupported CHECK behavior,
-- index/FK/view recreation, and restore from backup.

-- =========================================================================
-- 8. POSTFLIGHT ASSERTIONS
-- =========================================================================
-- Require all of the following before lifting write freeze:
-- * no NULL/negative aggregate quantities;
-- * for each barang, active loan sum <= jumlah_baik;
-- * derived available >= 0;
-- * aggregate sums match verified mappings and category totals;
-- * all six business tables, expected FKs/indexes, and views are present;
-- * legacy stock triggers are absent and new application owns stock logic;
-- * version is recorded once, only after successful postflight.
