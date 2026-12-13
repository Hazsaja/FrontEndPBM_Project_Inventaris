import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inventaris_v_pbm/data/kategori_api_service.dart';
import 'package:inventaris_v_pbm/model/kategori_model.dart';
import 'package:inventaris_v_pbm/page/barang.dart';

void main() {
  const baseUrl = 'http://localhost:8000/api';
  final expectedCategoriesUri = Uri.parse('$baseUrl/kategori.php');

  KategoriApiService serviceWith(MockClient client) => KategoriApiService(
        client: client,
        baseUrl: baseUrl,
        token: () => 'token-uji',
      );

  group('KategoriApiService', () {
    test('memetakan daftar kategori dan ID dari JSON API', () async {
      final service = serviceWith(MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url, expectedCategoriesUri);
        expect(request.headers['Authorization'], 'Bearer token-uji');
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'OK',
            'data': [
              {
                'id': 27,
                'nama_kategori': 'Sensor',
                'deskripsi': 'Sensor laboratorium',
                'created_at': '2026-12-10 12:00:00',
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }));

      final categories = await service.getAll();
      expect(categories, hasLength(1));
      expect(categories.single.id, 27);
      expect(categories.single.nama, 'Sensor');
      expect(categories.single.deskripsi, 'Sensor laboratorium');
    });

    test('mengirim id sebagai query saat mengambil detail kategori', () async {
      final service = serviceWith(MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url, Uri.parse('$baseUrl/kategori.php?id=7'));
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'id': 7, 'nama_kategori': 'Jaringan', 'deskripsi': ''},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }));

      final category = await service.getById(7);
      expect(category.id, 7);
      expect(category.nama, 'Jaringan');
    });

    test('mengubah error API menjadi pesan yang dapat ditampilkan', () async {
      final service = serviceWith(MockClient((request) async => http.Response(
            jsonEncode({
              'success': false,
              'error': 'Kategori "Sensor" sudah terdaftar.',
            }),
            409,
            headers: {'content-type': 'application/json'},
          )));

      await expectLater(
        service.create(nama: 'Sensor', deskripsi: ''),
        throwsA(
          isA<KategoriApiException>()
              .having((error) => error.statusCode, 'statusCode', 409)
              .having((error) => error.message, 'message',
                  'Kategori "Sensor" sudah terdaftar.'),
        ),
      );
    });

    test('model kategori mempertahankan ID untuk relasi barang', () {
      final category = Kategori.fromJson({
        'id': 9,
        'nama_kategori': 'Robotika',
        'deskripsi': '',
      });

      expect(category.id, 9);
      expect(category.toJson()['nama_kategori'], 'Robotika');
    });

    testWidgets('form Data Barang menampilkan kategori dari API',
        (tester) async {
      final service = serviceWith(MockClient((request) async => http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 37,
                  'nama_kategori': 'Kategori API Test',
                  'deskripsi': 'Kategori test',
                  'created_at': '2026-12-10 12:00:00',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          )));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: FormBarang(kategoriApiService: service)),
        ),
      );
      await tester.pumpAndSettle();

      // Form Barang kini juga punya dropdown Lokasi & Lab bertipe int,
      // jadi targeting harus spesifik memakai key dropdown kategori.
      final categoryDropdown = find.byKey(
        const ValueKey<String>('kategori-options-1'),
      );
      expect(categoryDropdown, findsOneWidget);
      await tester.ensureVisible(categoryDropdown);
      await tester.tap(categoryDropdown);
      await tester.pumpAndSettle();
      expect(find.text('Kategori API Test'), findsOneWidget);
    });
  });
}
