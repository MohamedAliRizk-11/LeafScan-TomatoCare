// lib/features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/errors/exceptions.dart';
import '../../../../core/utils/file_extension.dart';
import '../models/prediction_model.dart';

abstract interface class LeafScanRemoteDataSource {
  /// بيرفع الصورة للـ API ويرجّع الرد كـ model، أو يرمي [AppException].
  Future<PredictionModel> classify(String imagePath);
}

class LeafScanRemoteDataSourceImpl implements LeafScanRemoteDataSource {
  const LeafScanRemoteDataSourceImpl(this._dio);

  final Dio _dio;
  static int _requestSequence = 0;

  @override
  Future<PredictionModel> classify(String imagePath) async {
    // قبل أي طلب: الصيغة لازم تكون مدعومة، وإلا ما نبعتش ملف ونسمّيه صورة.
    final contentType = _contentTypeOf(imagePath);

    final requestId =
        'tc-${DateTime.now().toUtc().microsecondsSinceEpoch}-${_requestSequence++}';
    final requestTimer = Stopwatch()..start();
    int? uploadCompleteMs;

    try {
      final fileBytes = await File(imagePath).length();
      final formData = FormData.fromMap({
        ApiConstants.imageField: await MultipartFile.fromFile(
          imagePath,
          filename: _fileNameOf(imagePath),
          contentType: contentType,
        ),
      });

      debugPrint(
        '[TomatoCare] prediction_start request_id=$requestId '
        'file_bytes=$fileBytes timestamp=${DateTime.now().toUtc().toIso8601String()}',
      );

      final response = await _dio.post<Object?>(
        ApiConstants.predictPath,
        data: formData,
        options: Options(headers: {'X-Request-ID': requestId}),
        onSendProgress: (sent, total) {
          if (total > 0 && sent >= total) {
            uploadCompleteMs ??= requestTimer.elapsedMilliseconds;
          }
        },
      );

      final serverRequestId = response.headers.value('X-Request-ID');
      final serverProcessingMs = response.headers.value('X-API-Process-MS');
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw const InvalidResponseException(
          'response body is not a JSON object',
        );
      }
      final parseTimer = Stopwatch()..start();
      try {
        final model = PredictionModel.fromJson(data);
        debugPrint(
          '[TomatoCare] prediction_complete request_id=$requestId '
          'server_request_id=${serverRequestId ?? "missing"} '
          'upload_ms=${uploadCompleteMs?.toString() ?? "unavailable"} '
          'server_processing_ms=${serverProcessingMs ?? "unavailable"} '
          'parse_ms=${parseTimer.elapsedMilliseconds} '
          'total_ms=${requestTimer.elapsedMilliseconds} http_status=${response.statusCode} '
          'timestamp=${DateTime.now().toUtc().toIso8601String()}',
        );
        return model;
      } catch (error) {
        debugPrint(
          '[TomatoCare] prediction_parse_failed request_id=$requestId '
          'error_type=${error.runtimeType} elapsed_ms=${requestTimer.elapsedMilliseconds}',
        );
        rethrow;
      }
    } on DioException catch (error) {
      debugPrint(
        '[TomatoCare] prediction_http_failed request_id=$requestId '
        'dio_type=${error.type.name} http_status=${error.response?.statusCode ?? "none"} '
        'server_request_id=${error.response?.headers.value("X-Request-ID") ?? "missing"} '
        'elapsed_ms=${requestTimer.elapsedMilliseconds} '
        'underlying_error=${error.error?.runtimeType ?? "none"} '
        'timestamp=${DateTime.now().toUtc().toIso8601String()}',
      );
      throw _mapDioException(error);
    } on FileSystemException catch (error) {
      debugPrint(
        '[TomatoCare] image_file_failed request_id=$requestId '
        'error_type=${error.runtimeType} elapsed_ms=${requestTimer.elapsedMilliseconds}',
      );
      throw const BadRequestException();
    }
  }

  String _fileNameOf(String path) => path.split(RegExp(r'[\\/]')).last;

  /// السيرفر بيقبل image/* بس، فبنحدد النوع صراحةً من الامتداد.
  DioMediaType _contentTypeOf(String path) {
    return switch (fileExtensionOf(path)) {
      'jpg' || 'jpeg' => DioMediaType('image', 'jpeg'),
      'png' => DioMediaType('image', 'png'),
      _ => throw const UnsupportedImageException(),
    };
  }

  AppException _mapDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const RequestTimeoutException();
      case DioExceptionType.connectionError:
        return const NoConnectionException();
      case DioExceptionType.badResponse:
        return _fromStatusCode(error.response?.statusCode, error.response?.data);
      case DioExceptionType.badCertificate:
        // مش بنتجاوز فحص الشهادات أبداً
        return const ServerException();
      case DioExceptionType.cancel:
      case DioExceptionType.unknown:
        return _fromUnderlyingError(error.error);
    }
  }

  AppException _fromStatusCode(int? statusCode, Object? responseData) {
    final detail = responseData is Map ? responseData['detail'] : null;
    final code = detail is Map ? detail['code'] : null;
    if (code == 'uncertain_prediction') {
      return const UncertainPredictionException();
    }
    if (code == 'low_quality_image') {
      return const LowQualityImageException();
    }
    if (code == 'image_too_large' || statusCode == 413) {
      return const UploadTooLargeException();
    }
    return switch (statusCode) {
      400 => const BadRequestException(),
      415 => const UnsupportedImageException(),
      422 => const BadRequestException(),
      _ => ServerException(statusCode: statusCode),
    };
  }

  AppException _fromUnderlyingError(Object? error) {
    if (error is SocketException) return const NoConnectionException();
    if (error is FormatException) {
      return const InvalidResponseException('response is not valid JSON');
    }
    return const UnexpectedException();
  }
}
