// lib/app/localization/failure_messages.dart
import '../../core/errors/failures.dart';
import 'app_strings.dart';

/// بيحوّل الـ Failure لرسالة عربي للمستخدم.
abstract final class FailureMessages {
  static String of(Failure failure) => switch (failure) {
    NoInternetFailure() => AppStrings.errorNoInternet,
    TimeoutFailure() => AppStrings.errorTimeout,
    ServerFailure() => AppStrings.errorServer,
    InvalidResponseFailure() => AppStrings.errorInvalidResponse,
    InvalidImageFailure() => AppStrings.errorInvalidImage,
    UnsupportedImageFailure() => AppStrings.errorUnsupportedImage,
    LowQualityImageFailure() => AppStrings.errorLowQualityImage,
    UploadTooLargeFailure() => AppStrings.errorUploadTooLarge,
    UncertainPredictionFailure() => AppStrings.errorUncertainPrediction,
    PermissionDeniedFailure() => AppStrings.errorCameraPermissionDenied,
    PermissionPermanentlyDeniedFailure() =>
      AppStrings.errorCameraPermissionPermanentlyDenied,
    ModelProcessingFailure() => AppStrings.errorModelProcessing,
    UnknownFailure() => AppStrings.errorUnknown,
  };
}
