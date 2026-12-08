import 'package:flutter_test/flutter_test.dart';
import 'package:inventaris_v_pbm/main.dart';
import 'package:inventaris_v_pbm/page/login.dart';

void main() {
  testWidgets('Halaman login tampil saat aplikasi dibuka', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
  });
}
