sealed class AppException implements Exception {
  const AppException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null ? message : '$message ($cause)';
}

final class ReaderException extends AppException {
  const ReaderException(super.message, [super.cause]);
}

final class StorageException extends AppException {
  const StorageException(super.message, [super.cause]);
}

final class SyncException extends AppException {
  const SyncException(super.message, [super.cause]);
}

final class OpdsException extends AppException {
  const OpdsException(super.message, [super.cause]);
}
