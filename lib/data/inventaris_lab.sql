-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Waktu pembuatan: 08 Des 2026 pada 03.15
-- Versi server: 10.4.32-MariaDB
-- Versi PHP: 8.0.30

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `inventaris_lab`
--

-- --------------------------------------------------------

--
-- Struktur dari tabel `barang`
--

CREATE TABLE `barang` (
  `id` int(10) UNSIGNED NOT NULL,
  `kode_barang` varchar(30) NOT NULL COMMENT 'Kode unik alat, mis: ALT-IoT-001',
  `nama_barang` varchar(150) NOT NULL,
  `kategori_id` int(10) UNSIGNED NOT NULL,
  `lokasi_id` int(10) UNSIGNED NOT NULL,
  `stok` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `satuan` varchar(20) NOT NULL DEFAULT 'unit' COMMENT 'unit, buah, set, lembar, dsb.',
  `kondisi` enum('bagus','rusak') NOT NULL DEFAULT 'bagus',
  `stok_minimum` int(10) UNSIGNED NOT NULL DEFAULT 1 COMMENT 'Alert jika stok <= nilai ini',
  `keterangan` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Master data alat/barang laboratorium';

-- --------------------------------------------------------

--
-- Struktur dari tabel `detail_permintaan`
--

CREATE TABLE `detail_permintaan` (
  `id` int(10) UNSIGNED NOT NULL,
  `permintaan_id` int(10) UNSIGNED NOT NULL,
  `barang_id` int(10) UNSIGNED NOT NULL,
  `jumlah` int(10) UNSIGNED NOT NULL DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Detail item dalam setiap permintaan peminjaman';

-- --------------------------------------------------------

--
-- Struktur dari tabel `kategori`
--

CREATE TABLE `kategori` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_kategori` varchar(100) NOT NULL,
  `deskripsi` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Kategori alat/barang lab';

--
-- Dumping data untuk tabel `kategori`
--

INSERT INTO `kategori` (`id`, `nama_kategori`, `deskripsi`, `created_at`) VALUES
(1, 'IoT (Internet of Things)', 'Perangkat dan komponen untuk proyek IoT', '2026-05-25 11:43:59'),
(2, 'Jaringan/Networking', 'Kabel, switch, router, dan perangkat jaringan', '2026-05-25 11:43:59'),
(3, 'Hardware/Elektronik', 'Komponen elektronik umum: resistor, kapasitor, IC, dsb.', '2026-05-25 11:43:59'),
(4, 'Robotika', 'Kit robot, motor servo, sensor, dan aktuator', '2026-05-25 11:43:59'),
(5, 'ATK Lab', 'Alat tulis dan perlengkapan administrasi laboratorium', '2026-05-25 11:43:59');

-- --------------------------------------------------------

--
-- Struktur dari tabel `lokasi`
--

CREATE TABLE `lokasi` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_lokasi` varchar(100) NOT NULL,
  `keterangan` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Lokasi penyimpanan alat/barang di area lab';

--
-- Dumping data untuk tabel `lokasi`
--

INSERT INTO `lokasi` (`id`, `nama_lokasi`, `keterangan`, `created_at`) VALUES
(1, 'Lab Komputer 1', 'Ruang laboratorium komputer lantai 1', '2026-05-25 11:43:59'),
(2, 'Lab Komputer 2', 'Ruang laboratorium komputer lantai 2', '2026-05-25 11:43:59'),
(3, 'Lemari Kit IoT', 'Lemari khusus penyimpanan kit dan modul IoT', '2026-05-25 11:43:59'),
(4, 'Rak Komponen', 'Rak berisi komponen elektronik terklasifikasi', '2026-05-25 11:43:59'),
(5, 'Ruang Aslab/Teknisi', 'Ruang penyimpanan alat khusus aslab dan teknisi', '2026-05-25 11:43:59');

-- --------------------------------------------------------

--
-- Struktur dari tabel `permintaan`
--

CREATE TABLE `permintaan` (
  `id` int(10) UNSIGNED NOT NULL,
  `mahasiswa_id` int(10) UNSIGNED NOT NULL,
  `keperluan` enum('praktikum','tugas_akhir','penelitian','lainnya') NOT NULL,
  `status` enum('menunggu','disetujui','ditolak','sedang_dipinjam','selesai') NOT NULL DEFAULT 'menunggu',
  `tgl_permintaan` date NOT NULL DEFAULT curdate(),
  `est_tgl_kembali` date NOT NULL COMMENT 'Estimasi tanggal pengembalian',
  `tgl_realisasi_kembali` date DEFAULT NULL COMMENT 'Tanggal pengembalian aktual',
  `catatan_admin` text DEFAULT NULL COMMENT 'Alasan penolakan atau catatan kondisi pengembalian',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Header permintaan peminjaman alat lab per sesi';

--
-- Trigger `permintaan`
--
DELIMITER $$
CREATE TRIGGER `trg_kembalikan_stok` AFTER UPDATE ON `permintaan` FOR EACH ROW BEGIN
  IF OLD.status != 'selesai' AND NEW.status = 'selesai' THEN
    UPDATE barang b
    INNER JOIN detail_permintaan dp ON dp.barang_id = b.id
    SET b.stok = b.stok + dp.jumlah
    WHERE dp.permintaan_id = NEW.id;
  END IF;
END
$$
DELIMITER ;
DELIMITER $$
CREATE TRIGGER `trg_kurangi_stok` AFTER UPDATE ON `permintaan` FOR EACH ROW BEGIN
  IF OLD.status != 'sedang_dipinjam' AND NEW.status = 'sedang_dipinjam' THEN
    UPDATE barang b
    INNER JOIN detail_permintaan dp ON dp.barang_id = b.id
    SET b.stok = b.stok - dp.jumlah
    WHERE dp.permintaan_id = NEW.id;
  END IF;
END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Struktur dari tabel `users`
--

CREATE TABLE `users` (
  `id` int(10) UNSIGNED NOT NULL,
  `nama_lengkap` varchar(100) NOT NULL,
  `npm_nidn` varchar(20) NOT NULL COMMENT 'Username login: NPM untuk mahasiswa, NIDN untuk dosen/aslab',
  `password_hash` varchar(255) NOT NULL,
  `role` enum('admin','aslab','mahasiswa') NOT NULL DEFAULT 'mahasiswa',
  `kelas` varchar(20) DEFAULT NULL,
  `angkatan` year(4) DEFAULT NULL,
  `no_hp` varchar(20) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='Pengguna sistem: Admin, Aslab, dan Mahasiswa';

--
-- Dumping data untuk tabel `users`
--

INSERT INTO `users` (`id`, `nama_lengkap`, `npm_nidn`, `password_hash`, `role`, `kelas`, `angkatan`, `no_hp`, `created_at`, `updated_at`) VALUES
(1, 'Administrator Lab', 'admin', '$2y$10$CHANGEME.HASH.IN.PRODUCTION.ONLY', 'admin', NULL, NULL, NULL, '2026-05-25 11:43:59', '2026-05-25 11:43:59');

-- --------------------------------------------------------

--
-- Stand-in struktur untuk tampilan `v_riwayat_sirkulasi`
-- (Lihat di bawah untuk tampilan aktual)
--
CREATE TABLE `v_riwayat_sirkulasi` (
`id_permintaan` int(10) unsigned
,`nama_mahasiswa` varchar(100)
,`npm` varchar(20)
,`kode_barang` varchar(30)
,`nama_barang` varchar(150)
,`jumlah` int(10) unsigned
,`keperluan` enum('praktikum','tugas_akhir','penelitian','lainnya')
,`status` enum('menunggu','disetujui','ditolak','sedang_dipinjam','selesai')
,`tgl_permintaan` date
,`est_tgl_kembali` date
,`tgl_realisasi_kembali` date
,`catatan_admin` text
);

-- --------------------------------------------------------

--
-- Stand-in struktur untuk tampilan `v_stok_barang`
-- (Lihat di bawah untuk tampilan aktual)
--
CREATE TABLE `v_stok_barang` (
`id` int(10) unsigned
,`kode_barang` varchar(30)
,`nama_barang` varchar(150)
,`nama_kategori` varchar(100)
,`nama_lokasi` varchar(100)
,`stok` int(10) unsigned
,`satuan` varchar(20)
,`kondisi` enum('bagus','rusak')
,`stok_minimum` int(10) unsigned
,`status_stok` varchar(11)
);

-- --------------------------------------------------------

--
-- Struktur untuk view `v_riwayat_sirkulasi`
--
DROP TABLE IF EXISTS `v_riwayat_sirkulasi`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_riwayat_sirkulasi`  AS SELECT `p`.`id` AS `id_permintaan`, `u`.`nama_lengkap` AS `nama_mahasiswa`, `u`.`npm_nidn` AS `npm`, `b`.`kode_barang` AS `kode_barang`, `b`.`nama_barang` AS `nama_barang`, `dp`.`jumlah` AS `jumlah`, `p`.`keperluan` AS `keperluan`, `p`.`status` AS `status`, `p`.`tgl_permintaan` AS `tgl_permintaan`, `p`.`est_tgl_kembali` AS `est_tgl_kembali`, `p`.`tgl_realisasi_kembali` AS `tgl_realisasi_kembali`, `p`.`catatan_admin` AS `catatan_admin` FROM (((`permintaan` `p` join `users` `u` on(`u`.`id` = `p`.`mahasiswa_id`)) join `detail_permintaan` `dp` on(`dp`.`permintaan_id` = `p`.`id`)) join `barang` `b` on(`b`.`id` = `dp`.`barang_id`)) ORDER BY `p`.`tgl_permintaan` DESC ;

-- --------------------------------------------------------

--
-- Struktur untuk view `v_stok_barang`
--
DROP TABLE IF EXISTS `v_stok_barang`;

CREATE ALGORITHM=UNDEFINED DEFINER=`root`@`localhost` SQL SECURITY DEFINER VIEW `v_stok_barang`  AS SELECT `b`.`id` AS `id`, `b`.`kode_barang` AS `kode_barang`, `b`.`nama_barang` AS `nama_barang`, `k`.`nama_kategori` AS `nama_kategori`, `l`.`nama_lokasi` AS `nama_lokasi`, `b`.`stok` AS `stok`, `b`.`satuan` AS `satuan`, `b`.`kondisi` AS `kondisi`, `b`.`stok_minimum` AS `stok_minimum`, CASE WHEN `b`.`stok` <= `b`.`stok_minimum` THEN 'stok_rendah' ELSE 'aman' END AS `status_stok` FROM ((`barang` `b` join `kategori` `k` on(`k`.`id` = `b`.`kategori_id`)) join `lokasi` `l` on(`l`.`id` = `b`.`lokasi_id`)) ;

--
-- Indexes for dumped tables
--

--
-- Indeks untuk tabel `barang`
--
ALTER TABLE `barang`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `kode_barang` (`kode_barang`),
  ADD KEY `fk_barang_kategori` (`kategori_id`),
  ADD KEY `fk_barang_lokasi` (`lokasi_id`),
  ADD KEY `idx_kondisi` (`kondisi`),
  ADD KEY `idx_stok_min` (`stok`,`stok_minimum`);

--
-- Indeks untuk tabel `detail_permintaan`
--
ALTER TABLE `detail_permintaan`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_permintaan_barang` (`permintaan_id`,`barang_id`),
  ADD KEY `fk_detail_barang` (`barang_id`);

--
-- Indeks untuk tabel `kategori`
--
ALTER TABLE `kategori`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `nama_kategori` (`nama_kategori`);

--
-- Indeks untuk tabel `lokasi`
--
ALTER TABLE `lokasi`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `nama_lokasi` (`nama_lokasi`);

--
-- Indeks untuk tabel `permintaan`
--
ALTER TABLE `permintaan`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_status` (`status`),
  ADD KEY `idx_mahasiswa` (`mahasiswa_id`),
  ADD KEY `idx_tgl` (`tgl_permintaan`);

--
-- Indeks untuk tabel `users`
--
ALTER TABLE `users`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `npm_nidn` (`npm_nidn`),
  ADD KEY `idx_role` (`role`);

--
-- AUTO_INCREMENT untuk tabel yang dibuang
--

--
-- AUTO_INCREMENT untuk tabel `barang`
--
ALTER TABLE `barang`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT untuk tabel `detail_permintaan`
--
ALTER TABLE `detail_permintaan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT untuk tabel `kategori`
--
ALTER TABLE `kategori`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT untuk tabel `lokasi`
--
ALTER TABLE `lokasi`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT untuk tabel `permintaan`
--
ALTER TABLE `permintaan`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT untuk tabel `users`
--
ALTER TABLE `users`
  MODIFY `id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- Ketidakleluasaan untuk tabel pelimpahan (Dumped Tables)
--

--
-- Ketidakleluasaan untuk tabel `barang`
--
ALTER TABLE `barang`
  ADD CONSTRAINT `fk_barang_kategori` FOREIGN KEY (`kategori_id`) REFERENCES `kategori` (`id`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_barang_lokasi` FOREIGN KEY (`lokasi_id`) REFERENCES `lokasi` (`id`) ON UPDATE CASCADE;

--
-- Ketidakleluasaan untuk tabel `detail_permintaan`
--
ALTER TABLE `detail_permintaan`
  ADD CONSTRAINT `fk_detail_barang` FOREIGN KEY (`barang_id`) REFERENCES `barang` (`id`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_detail_permintaan` FOREIGN KEY (`permintaan_id`) REFERENCES `permintaan` (`id`) ON DELETE CASCADE ON UPDATE CASCADE;

--
-- Ketidakleluasaan untuk tabel `permintaan`
--
ALTER TABLE `permintaan`
  ADD CONSTRAINT `fk_permintaan_user` FOREIGN KEY (`mahasiswa_id`) REFERENCES `users` (`id`) ON UPDATE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
