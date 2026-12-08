import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart'
    show Database, OpenDatabaseOptions, databaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart'
    show databaseFactoryFfiWeb;

/// Database lokal aplikasi.
///
/// Skema di bawah adalah terjemahan SQLite dari `lib/data/inventaris_lab.sql`
/// (dump MariaDB). File `.sql` aslinya tidak bisa dijalankan langsung oleh
/// SQLite karena memakai sintaks MySQL (ENGINE, ENUM, trigger, view), jadi
/// tabel yang dipakai aplikasi dibuat ulang di sini dan data awalnya
/// (kategori + lokasi) disalin dari dump tersebut.
///
/// Catatan: file `.sql` tetap disimpan sebagai dokumentasi sumber data,
/// bukan sebagai database yang dibaca saat runtime.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _databaseName = 'inventaris_lab.db';
  static const int _databaseVersion = 1;

  Database? _database;

  Future<Database> get database async => _database ??= await _open();

  /// Tutup koneksi (dipakai saat pengujian atau logout paksa).
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<Database> _open() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final String path = kIsWeb
        ? _databaseName
        : p.join(await databaseFactory.getDatabasesPath(), _databaseName);

    return databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    for (final statement in _schemaStatements) {
      await db.execute(statement);
    }
    await _seed(db);
  }

  Future<void> _seed(Database db) async {
    final batch = db.batch();

    const kategori = [
      [
        1,
        'IoT (Internet of Things)',
        'Perangkat dan komponen untuk proyek IoT',
      ],
      [
        2,
        'Jaringan/Networking',
        'Kabel, switch, router, dan perangkat jaringan',
      ],
      [
        3,
        'Hardware/Elektronik',
        'Komponen elektronik umum: resistor, kapasitor, IC, dsb.',
      ],
      [
        4,
        'Robotika',
        'Kit robot, motor servo, sensor, dan aktuator',
      ],
      [
        5,
        'ATK Lab',
        'Alat tulis dan perlengkapan administrasi laboratorium',
      ],
    ];

    for (final row in kategori) {
      batch.insert('kategori', {
        'id': row[0],
        'nama_kategori': row[1],
        'deskripsi': row[2],
        'created_at': '2026-05-25 11:43:59',
      });
    }

    const lokasi = [
      [1, 'Lab Komputer 1', 'Ruang laboratorium komputer lantai 1'],
      [2, 'Lab Komputer 2', 'Ruang laboratorium komputer lantai 2'],
      [3, 'Lemari Kit IoT', 'Lemari khusus penyimpanan kit dan modul IoT'],
      [4, 'Rak Komponen', 'Rak berisi komponen elektronik terklasifikasi'],
      [
        5,
        'Ruang Aslab/Teknisi',
        'Ruang penyimpanan alat khusus aslab dan teknisi',
      ],
    ];

    for (final row in lokasi) {
      batch.insert('lokasi', {
        'id': row[0],
        'nama_lokasi': row[1],
        'keterangan': row[2],
        'created_at': '2026-05-25 11:43:59',
      });
    }

    await batch.commit(noResult: true);
  }

  static const List<String> _schemaStatements = [
    '''
    CREATE TABLE kategori (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama_kategori TEXT NOT NULL UNIQUE,
      deskripsi TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
    ''',
    '''
    CREATE TABLE lokasi (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama_lokasi TEXT NOT NULL UNIQUE,
      keterangan TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
    ''',
    '''
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      nama_lengkap TEXT NOT NULL,
      npm_nidn TEXT NOT NULL UNIQUE,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL DEFAULT 'mahasiswa'
          CHECK (role IN ('admin', 'aslab', 'mahasiswa')),
      kelas TEXT,
      angkatan INTEGER,
      no_hp TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
    ''',
    '''
    CREATE TABLE barang (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kode_barang TEXT NOT NULL UNIQUE,
      nama_barang TEXT NOT NULL,
      kategori_id INTEGER NOT NULL
          REFERENCES kategori (id) ON UPDATE CASCADE,
      lokasi_id INTEGER NOT NULL
          REFERENCES lokasi (id) ON UPDATE CASCADE,
      stok INTEGER NOT NULL DEFAULT 0,
      satuan TEXT NOT NULL DEFAULT 'unit',
      kondisi TEXT NOT NULL DEFAULT 'bagus'
          CHECK (kondisi IN ('bagus', 'rusak')),
      stok_minimum INTEGER NOT NULL DEFAULT 1,
      keterangan TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
    ''',
    '''
    CREATE TABLE permintaan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      mahasiswa_id INTEGER NOT NULL
          REFERENCES users (id) ON UPDATE CASCADE,
      keperluan TEXT NOT NULL
          CHECK (keperluan IN ('praktikum', 'tugas_akhir', 'penelitian', 'lainnya')),
      status TEXT NOT NULL DEFAULT 'menunggu'
          CHECK (status IN ('menunggu', 'disetujui', 'ditolak', 'sedang_dipinjam', 'selesai')),
      tgl_permintaan TEXT NOT NULL DEFAULT (date('now')),
      est_tgl_kembali TEXT NOT NULL,
      tgl_realisasi_kembali TEXT,
      catatan_admin TEXT,
      created_at TEXT NOT NULL DEFAULT (datetime('now')),
      updated_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
    ''',
    '''
    CREATE TABLE detail_permintaan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      permintaan_id INTEGER NOT NULL
          REFERENCES permintaan (id) ON DELETE CASCADE ON UPDATE CASCADE,
      barang_id INTEGER NOT NULL
          REFERENCES barang (id) ON UPDATE CASCADE,
      jumlah INTEGER NOT NULL DEFAULT 1,
      UNIQUE (permintaan_id, barang_id)
    )
    ''',
    'CREATE INDEX idx_barang_kategori ON barang (kategori_id)',
    'CREATE INDEX idx_barang_lokasi ON barang (lokasi_id)',
    'CREATE INDEX idx_permintaan_status ON permintaan (status)',
  ];
}
