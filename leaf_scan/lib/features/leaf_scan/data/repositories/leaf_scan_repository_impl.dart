// lib/features/leaf_scan/data/repositories/leaf_scan_repository_impl.dart
import 'package:flutter/foundation.dart';

import '../../../../core/constants/leaf_classes.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../domain/entities/class_score.dart';
import '../../domain/entities/leaf_prediction.dart';
import '../../domain/repositories/leaf_scan_repository.dart';
import '../datasources/leaf_scan_remote_data_source.dart';
import '../models/prediction_model.dart';

class LeafScanRepositoryImpl implements LeafScanRepository {
  const LeafScanRepositoryImpl(this._remoteDataSource);

  /// عدد البدائل غير التصنيف الأساسي (التصميم بيعرض اتنين).
  static const int maxAlternatives = 2;

  final LeafScanRemoteDataSource _remoteDataSource;

  @override
  Future<Result<LeafPrediction>> classify(String imagePath) async {
    try {
      final model = await _remoteDataSource.classify(imagePath);
      final prediction = _toPrediction(model);
      if (prediction == null) {
        return const Err<LeafPrediction>(InvalidResponseFailure());
      }
      return Ok<LeafPrediction>(prediction);
    } on AppException catch (exception) {
      debugPrint('classify failed: ${exception.runtimeType}');
      if (exception is InvalidResponseException) {
        debugPrint('reason: ${exception.reason}');
      }
      return Err<LeafPrediction>(_toFailure(exception));
    } catch (error) {
      // الـ repository عمره ما بيرمي: أي خطأ غير متوقع بيتحول لـ Failure.
      debugPrint('classify failed unexpectedly: ${error.runtimeType}');
      return const Err<LeafPrediction>(UnknownFailure());
    }
  }

  /// بيحوّل رد الـ API للـ domain. بيرجّع null لو في اسم فئة مش معروف
  /// (يعني الـ labels في المودل والتطبيق مش متطابقة).
  LeafPrediction? _toPrediction(PredictionModel model) {
    final primary = LeafClasses.byApiId(model.predictedClass);
    if (primary == null) {
      _logUnknownClass(model.predictedClass);
      return null;
    }

    final alternatives = <ClassScore>[];
    for (final score in model.topPredictions) {
      // التصنيف الأساسي بيتكرر جوه top_predictions: بنستبعده من البدائل
      if (score.className == model.predictedClass) continue;
      if (alternatives.length == maxAlternatives) break;

      final info = LeafClasses.byApiId(score.className);
      if (info == null) {
        _logUnknownClass(score.className);
        return null;
      }
      alternatives.add(
        ClassScore(classId: info.id, confidence: score.confidencePercent / 100),
      );
    }

    return LeafPrediction(
      classId: primary.id,
      confidence: model.confidencePercent / 100,
      alternatives: alternatives,
    );
  }

  void _logUnknownClass(String apiName) {
    debugPrint('API returned an unknown class name: $apiName');
  }

  Failure _toFailure(AppException exception) => switch (exception) {
    NoConnectionException() => const NoInternetFailure(),
    RequestTimeoutException() => const TimeoutFailure(),
    BadRequestException() => const InvalidImageFailure(),
    UnsupportedImageException() => const UnsupportedImageFailure(),
    LowQualityImageException() => const LowQualityImageFailure(),
    UploadTooLargeException() => const UploadTooLargeFailure(),
    UncertainPredictionException() => const UncertainPredictionFailure(),
    ServerException(:final statusCode) =>
      statusCode == 500
          ? const ModelProcessingFailure()
          : const ServerFailure(),
    InvalidResponseException() => const InvalidResponseFailure(),
    UnexpectedException() => const UnknownFailure(),
  };
}
