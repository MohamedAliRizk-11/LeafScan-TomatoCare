// lib/core/errors/failures.dart

/// أنواع الأخطاء اللي الـ UI بيفهمها. مفيش رسائل هنا (الرسائل العربي
/// في failure_messages.dart) ومفيش exceptions خام بتوصل للـ UI.
///
/// الـ sealed معناه إن أي switch على Failure لازم يغطي كل الأنواع،
/// وأي نوع جديد هيعمل compile error في الأماكن الناقصة.
sealed class Failure {
  const Failure();
}

final class NoInternetFailure extends Failure {
  const NoInternetFailure();
}

final class TimeoutFailure extends Failure {
  const TimeoutFailure();
}

final class ServerFailure extends Failure {
  const ServerFailure();
}

final class InvalidResponseFailure extends Failure {
  const InvalidResponseFailure();
}

final class InvalidImageFailure extends Failure {
  const InvalidImageFailure();
}

final class UnsupportedImageFailure extends Failure {
  const UnsupportedImageFailure();
}

final class LowQualityImageFailure extends Failure {
  const LowQualityImageFailure();
}

final class UploadTooLargeFailure extends Failure {
  const UploadTooLargeFailure();
}

final class UncertainPredictionFailure extends Failure {
  const UncertainPredictionFailure();
}

final class PermissionDeniedFailure extends Failure {
  const PermissionDeniedFailure();
}

final class PermissionPermanentlyDeniedFailure extends Failure {
  const PermissionPermanentlyDeniedFailure();
}

final class ModelProcessingFailure extends Failure {
  const ModelProcessingFailure();
}

final class UnknownFailure extends Failure {
  const UnknownFailure();
}
