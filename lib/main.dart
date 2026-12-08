import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/sidennavbar/customAppBar.dart';
import 'package:inventaris_v_pbm/auth/role_guard.dart';
import 'package:inventaris_v_pbm/page/belum_tersedia.dart';
import 'package:inventaris_v_pbm/page/dashboard_user.dart';
import 'package:inventaris_v_pbm/page/users.dart';
import 'package:inventaris_v_pbm/sidennavbar/current_user_app_bar.dart';
import 'package:inventaris_v_pbm/page/profil.dart';
import 'sidennavbar/sidebar.dart';
import 'page/barang.dart';
import 'page/lokasi.dart';
import 'page/katalog.dart';
import 'page/login.dart';
import 'page/kategori.dart';

//Jadi setiap kalian bikin page baru tolong diimport disini.
void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LoginPage(),
      routes: {
        //jangan lupa masukin diroute sesuai contoh.
        //untuk nama kayak main.dart itu bisa lihat di sidebar.dart
        'login.dart': (context) => LoginPage(),
        'main.dart': (context) => HomePage(),
        'barang.dart': (context) => Barang()
      },
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      //nanti saat kalian bikin appbar tinggal pakai CustomAppBar(jangan lupa import)
      appBar: CustomAppBar(),
      //untuk sidebar pake drawer trs pake MyDrawer dan currentroute nya sama kayak nama filenya.
      drawer: MyDrawer(currentroute: 'main.dart'),
      //disini nanti isinya lihat contoh barang.dart di folder page
      body: Center(child: Text("Content dari Dashboard")),
    );
  }
}
