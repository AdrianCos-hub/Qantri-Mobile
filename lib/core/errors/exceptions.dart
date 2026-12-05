class ServerException implements Exception {
  final String message;
  const ServerException([this.message = 'Terjadi kesalahan pada server.']);
}

class AppAuthException implements Exception {
  final String message;
  const AppAuthException([this.message = 'Gagal melakukan otentikasi.']);
}

class AntiSpamException implements Exception {
  final String message;
  const AntiSpamException([this.message = 'Pelanggan sudah memiliki antrean aktif hari ini.']);
}
