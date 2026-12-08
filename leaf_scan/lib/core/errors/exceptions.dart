// lib/core/errors/exceptions.dart

/// أخطاء طبقة الـ data (الشبكة والـ JSON). الـ repository بيحوّلها لـ Failure
/// قبل ما توصل للـ domain، فالـ UI عمره ما بيشوفها.
sealed class AppException implements Exception {
  const AppException();
}

/// مفيش اتصال بالسيرفر (نت مقطوع أو السيرفر مقفول).
final class NoConnectionException extends AppException {
  const NoConnectionException();
}

/// الاتصال أو الرد أخد وقت أطول من المسموح.
final class RequestTimeoutException extends AppException {
  const RequestTimeoutException();
}

/// السيرفر رفض الصورة (400 / 413 / 415).
final class BadRequestException extends AppException {
  const BadRequestException();
}

final class LowQualityImageException extends AppException {
  const LowQualityImageException();
}

final class UnsupportedImageException extends AppException {
  const UnsupportedImageException();
}

final class UploadTooLargeException extends AppException {
  const UploadTooLargeException();
}

final class UncertainPredictionException extends AppException {
  const UncertainPredictionException();
}

/// السيرفر رجّع خطأ (500 أو غيره).
final class ServerException extends AppException {
  const ServerException({this.statusCode});

  final int? statusCode;
}

/// الرد وصل بس شكله مش زي المتوقع.
final class InvalidResponseException extends AppException {
  const InvalidResponseException(this.reason);

  /// للـ log فقط، مش بتتعرض للمستخدم.
  final String reason;
}

/// أي خطأ غير متوقع.
final class UnexpectedException extends AppException {
  const UnexpectedException();
}
