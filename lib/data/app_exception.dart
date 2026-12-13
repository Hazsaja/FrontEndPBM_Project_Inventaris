/// Pesan kesalahan yang aman ditampilkan langsung kepada pengguna.
class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}
