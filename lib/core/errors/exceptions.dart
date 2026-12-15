class AppException implements Exception {
  final String message;
  final String? code;

  const AppException(this.message, {this.code});

  @override
  String toString() => message;
}

class AuthAppException extends AppException {
  const AuthAppException(super.message, {super.code});
}

class ServerAppException extends AppException {
  const ServerAppException(super.message, {super.code});
}

class ValidationAppException extends AppException {
  const ValidationAppException(super.message, {super.code});
}
