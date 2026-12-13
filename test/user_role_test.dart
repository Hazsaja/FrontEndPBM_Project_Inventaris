import 'package:flutter_test/flutter_test.dart';
import 'package:inventaris_v_pbm/auth/auth_service.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';

void main() {
  group('Hak akses role', () {
    test('laboran memakai panel admin tanpa akses Data User', () {
      expect(UserRole.aslab.isStaff, isTrue);
      expect(UserRole.aslab.canManageUsers, isFalse);
    });

    test('admin memakai panel admin dan boleh mengelola user', () {
      expect(UserRole.admin.isStaff, isTrue);
      expect(UserRole.admin.canManageUsers, isTrue);
    });

    test('mahasiswa tetap di portal mahasiswa', () {
      expect(UserRole.mahasiswa.isStaff, isFalse);
      expect(UserRole.mahasiswa.canManageUsers, isFalse);
    });

    test('halaman awal mengikuti role', () {
      expect(homeRouteFor(UserRole.admin), 'main.dart');
      expect(homeRouteFor(UserRole.aslab), 'main.dart');
      expect(homeRouteFor(UserRole.mahasiswa), 'dashboard_user.dart');
    });
  });
}
