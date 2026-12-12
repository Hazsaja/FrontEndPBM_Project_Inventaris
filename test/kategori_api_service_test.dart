import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inventaris_v_pbm/data/kategori_api_service.dart';
import 'package:inventaris_v_pbm/model/kategori_model.dart';
import 'package:inventaris_v_pbm/page/barang.dart';

void main() {
  const configuredBaseUrl = String.fromEnvironment(
    'CATEGORY_API_BASE_URL',
    defaultValue:
        'http://localhost/FrontEndPBM_Project_Inventaris/backend/category-api/public',
  );
  final expectedCategoriesUri = Uri.parse(
    '${configuredBaseUrl.replaceFirst(RegExp(r"/+$"), "")}/api/categories',
  );

  group('KategoriApiService', () {
    test('memetakan daftar kategori dan ID dari JSON API', () async {
      final service = KategoriApiService(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url, expectedCategoriesUri);
          return http.Response(
            jsonEncode({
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
        }),
      );

      final categories = await service.getAll();
      expect(categories, hasLength(1));
      expect(categories.single.id, 27);
      expect(categories.single.nama, 'Sensor');
      expect(categories.single.deskripsi, 'Sensor laboratorium');
    });

    test('mengubah error validasi API menjadi pesan yang dapat ditampilkan',
        () async {
      final service = KategoriApiService(
        client: MockClient((request) async => http.Response(
              jsonEncode({
                'error': {
                  'code': 'validation_error',
                  'message': 'Validasi gagal.',
                  'fields': {'nama_kategori': 'Nama kategori wajib diisi.'},
                },
              }),
              422,
              headers: {'content-type': 'application/json'},
            )),
      );

      await expectLater(
        service.create(nama: '', deskripsi: ''),
        throwsA(
          isA<KategoriApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            422,
          ),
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
      final service = KategoriApiService(
        client: MockClient((request) async => http.Response(
              jsonEncode({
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
            )),
      );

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
