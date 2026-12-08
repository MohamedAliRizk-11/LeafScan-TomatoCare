// Live transport integration test. Start FastAPI before running:
// flutter test --dart-define=TOMATOCARE_RUN_LIVE_API_TEST=true test/live_api_integration_test.dart
// TEST_API_BASE_URL and TEST_IMAGE_DIR can be supplied with --dart-define.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/constants/leaf_classes.dart';
import 'package:leaf_scan/core/errors/result.dart';
import 'package:leaf_scan/features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart';
import 'package:leaf_scan/features/leaf_scan/data/repositories/leaf_scan_repository_impl.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';

const _baseUrl = String.fromEnvironment(
  'TEST_API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000',
);
const _imageDirectory = String.fromEnvironment(
  'TEST_IMAGE_DIR',
  defaultValue: r'D:\Downloads\TomatoCare_Dataset\val\bacterial_spot',
);
const _runLiveTest = bool.fromEnvironment('TOMATOCARE_RUN_LIVE_API_TEST');

void main() {
  test(
    'Flutter datasource uploads a real VALIDATION image and maps the API result',
    () async {
      final candidates =
          Directory(_imageDirectory)
              .listSync()
              .whereType<File>()
              .where((file) => file.path.toLowerCase().endsWith('.jpg'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      expect(
        candidates,
        isNotEmpty,
        reason: 'No JPG found in $_imageDirectory',
      );
      final imagePath = candidates.first.path;

      final dio = Dio(
        BaseOptions(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      final health = await dio.get<Object?>('/health');
      expect(health.statusCode, 200);
      expect((health.data as Map<String, dynamic>)['model_loaded'], isTrue);

      final dataSource = LeafScanRemoteDataSourceImpl(dio);
      final rawPrediction = await dataSource.classify(imagePath);
      expect(LeafClasses.byApiId(rawPrediction.predictedClass), isNotNull);
      expect(rawPrediction.confidencePercent, inInclusiveRange(0, 100));
      expect(rawPrediction.topPredictions, hasLength(3));

      final repository = LeafScanRepositoryImpl(dataSource);
      final mappedResult = await repository.classify(imagePath);
      expect(mappedResult, isA<Ok<LeafPrediction>>());
      final prediction = (mappedResult as Ok<LeafPrediction>).value;
      expect(LeafClasses.byId(prediction.classId), isNotNull);
      expect(
        prediction.confidence,
        closeTo(rawPrediction.confidencePercent / 100, 0.0001),
      );
    },
    skip: !_runLiveTest,
  );
}
