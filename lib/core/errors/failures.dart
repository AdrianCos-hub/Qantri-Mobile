abstract class Failure {
  final String message;
  const Failure(this.message);
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Terjadi kesalahan pada server.']);
}

class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Autentikasi gagal.']);
}

class AntiSpamFailure extends Failure {
  const AntiSpamFailure([super.message = 'Anda sudah memiliki antrean aktif pada tenant ini.']);
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Koneksi internet bermasalah.']);
}

