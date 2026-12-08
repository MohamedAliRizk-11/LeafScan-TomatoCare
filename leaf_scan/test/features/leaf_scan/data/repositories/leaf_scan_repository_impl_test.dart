// test/features/leaf_scan/data/repositories/leaf_scan_repository_impl_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/constants/leaf_classes.dart';
import 'package:leaf_scan/core/errors/exceptions.dart';
import 'package:leaf_scan/core/errors/failures.dart';
import 'package:leaf_scan/core/errors/result.dart';
import 'package:leaf_scan/features/leaf_scan/data/datasources/leaf_scan_remote_data_source.dart';
import 'package:leaf_scan/features/leaf_scan/data/models/class_score_model.dart';
import 'package:leaf_scan/features/leaf_scan/data/models/prediction_model.dart';
import 'package:leaf_scan/features/leaf_scan/data/repositories/leaf_scan_repository_impl.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';

/// data source وهمي للاختبار بس: بيرد بالنتيجة اللي نحددها ويسجّل المسارات.
class _FakeRemoteDataSource implements LeafScanRemoteDataSource {
  _FakeRemoteDataSource(this._handler);

  final Future<PredictionModel> Function(String imagePath) _handler;
  final List<String> receivedPaths = [];

  @override
  Future<PredictionModel> classify(String imagePath) {
    receivedPaths.add(imagePath);
    return _handler(imagePath);
  }
}

PredictionModel _model(
  String primary,
  double confidence,
  List<(String, double)> top,
) {
  return PredictionModel(
    predictedClass: primary,
    confidencePercent: confidence,
    topPredictions: [
      for (final (name, percent) in top)
        ClassScoreModel(className: name, confidencePercent: percent),
    ],
  );
}

LeafScanRepositoryImpl _repositoryReturning(PredictionModel model) {
  return LeafScanRepositoryImpl(_FakeRemoteDataSource((_) async => model));
}

LeafPrediction _okValue(Result<LeafPrediction> result) {
  expect(result, isA<Ok<LeafPrediction>>());
  return (result as Ok<LeafPrediction>).value;
}

void main() {
  group('نجاح', () {
    test(
      'بيحوّل الرد لـ LeafPrediction (ثقة 0..1 وبدائل بدون الأساسي)',
      () async {
        final repository = _repositoryReturning(
          _model('late_blight', 87, [
            ('late_blight', 87),
            ('early_blight', 8),
            ('target_spot', 3),
          ]),
        );

        final prediction = _okValue(await repository.classify('/leaf.jpg'));

        expect(prediction.classId, 'late_blight');
        expect(prediction.confidence, closeTo(0.87, 1e-9));
        expect(prediction.alternatives.map((a) => a.classId), [
          'early_blight',
          'target_spot',
        ]);
        expect(prediction.alternatives[0].confidence, closeTo(0.08, 1e-9));
        expect(prediction.alternatives[1].confidence, closeTo(0.03, 1e-9));
      },
    );

    test('مثال الـ API (100% والباقي 0%) بيشتغل', () async {
      final repository = _repositoryReturning(
        _model('early_blight', 100, [
          ('early_blight', 100),
          ('late_blight', 0),
          ('tomato_mosaic_virus', 0),
        ]),
      );

      final prediction = _okValue(await repository.classify('/leaf.jpg'));

      expect(prediction.classId, 'early_blight');
      expect(prediction.confidence, 1.0);
      expect(prediction.alternatives.map((a) => a.classId), [
        'late_blight',
        'mosaic_virus',
      ]);
    });

    test('بيمرر مسار الصورة للـ data source', () async {
      final dataSource = _FakeRemoteDataSource(
        (_) async => _model('healthy', 95, [('healthy', 95)]),
      );

      await LeafScanRepositoryImpl(dataSource).classify('/some/leaf.jpg');

      expect(dataSource.receivedPaths, ['/some/leaf.jpg']);
    });

    test('بدائل أكتر من اتنين: بياخد أول اتنين بس', () async {
      final repository = _repositoryReturning(
        _model('late_blight', 70, [
          ('late_blight', 70),
          ('early_blight', 15),
          ('target_spot', 10),
          ('leaf_mold', 5),
        ]),
      );

      final prediction = _okValue(await repository.classify('/leaf.jpg'));

      expect(
        prediction.alternatives.length,
        LeafScanRepositoryImpl.maxAlternatives,
      );
      expect(prediction.alternatives.map((a) => a.classId), [
        'early_blight',
        'target_spot',
      ]);
    });

    test('الأساسي مش موجود في top_predictions: البدائل أول اتنين', () async {
      final repository = _repositoryReturning(
        _model('healthy', 90, [('early_blight', 6), ('target_spot', 4)]),
      );

      final prediction = _okValue(await repository.classify('/leaf.jpg'));

      expect(prediction.classId, 'healthy');
      expect(prediction.alternatives.map((a) => a.classId), [
        'early_blight',
        'target_spot',
      ]);
    });

    test('top_predictions فاضية: نتيجة من غير بدائل', () async {
      final repository = _repositoryReturning(_model('healthy', 90, []));

      final prediction = _okValue(await repository.classify('/leaf.jpg'));

      expect(prediction.alternatives, isEmpty);
    });
  });

  group('تحويل أسماء الـ API لـ ids داخلية', () {
    test('التلاتة المختلفين بيتحولوا للـ id الداخلي (أساسي وبديل)', () async {
      const pairs = {
        'spider_mites_two_spotted_spider_mite': 'spider_mites',
        'tomato_mosaic_virus': 'mosaic_virus',
        'tomato_yellow_leaf_curl_virus': 'yellow_leaf_curl_virus',
      };

      for (final entry in pairs.entries) {
        final asPrimary = _okValue(
          await _repositoryReturning(
            _model(entry.key, 80, [(entry.key, 80)]),
          ).classify('/leaf.jpg'),
        );
        expect(asPrimary.classId, entry.value);

        final asAlternative = _okValue(
          await _repositoryReturning(
            _model('healthy', 80, [('healthy', 80), (entry.key, 10)]),
          ).classify('/leaf.jpg'),
        );
        expect(asAlternative.alternatives.single.classId, entry.value);
      }
    });

    test(
      'الفئات العشر كلها بتشتغل وبترجع كلاس موجود في الـ registry',
      () async {
        for (final leafClass in LeafClasses.all) {
          final prediction = _okValue(
            await _repositoryReturning(
              _model(leafClass.apiId, 90, [(leafClass.apiId, 90)]),
            ).classify('/leaf.jpg'),
          );

          expect(prediction.classId, leafClass.id);
          expect(LeafClasses.byId(prediction.classId), same(leafClass));
        }
      },
    );
  });

  group('رد فيه اسم مجهول', () {
    void expectInvalidResponse(Result<LeafPrediction> result) {
      expect(
        result,
        isA<Err<LeafPrediction>>().having(
          (r) => r.failure,
          'failure',
          isA<InvalidResponseFailure>(),
        ),
      );
    }

    test('تصنيف أساسي مجهول = InvalidResponseFailure', () async {
      final result = await _repositoryReturning(
        _model('unknown_disease', 90, [('unknown_disease', 90)]),
      ).classify('/leaf.jpg');

      expectInvalidResponse(result);
    });

    test('بديل مجهول = InvalidResponseFailure (مش بيتجاهل)', () async {
      final result = await _repositoryReturning(
        _model('late_blight', 80, [
          ('late_blight', 80),
          ('unknown_disease', 10),
        ]),
      ).classify('/leaf.jpg');

      expectInvalidResponse(result);
    });

    test('الـ id الداخلي مش اسم API: بيترفض', () async {
      final result = await _repositoryReturning(
        _model('spider_mites', 80, [('spider_mites', 80)]),
      ).classify('/leaf.jpg');

      expectInvalidResponse(result);
    });
  });

  group('تحويل الـ exceptions لـ Failures', () {
    final mapping = <AppException, Matcher>{
      const NoConnectionException(): isA<NoInternetFailure>(),
      const RequestTimeoutException(): isA<TimeoutFailure>(),
      const BadRequestException(): isA<InvalidImageFailure>(),
      const UploadTooLargeException(): isA<UploadTooLargeFailure>(),
      const UnsupportedImageException(): isA<UnsupportedImageFailure>(),
      const LowQualityImageException(): isA<LowQualityImageFailure>(),
      const UncertainPredictionException(): isA<UncertainPredictionFailure>(),
      const ServerException(statusCode: 500): isA<ModelProcessingFailure>(),
      const ServerException(statusCode: 503): isA<ServerFailure>(),
      const ServerException(): isA<ServerFailure>(),
      const InvalidResponseException('bad'): isA<InvalidResponseFailure>(),
      const UnexpectedException(): isA<UnknownFailure>(),
    };

    var index = 0;
    for (final entry in mapping.entries) {
      index++;
      test('${entry.key.runtimeType} (#$index)', () async {
        final repository = LeafScanRepositoryImpl(
          _FakeRemoteDataSource((_) async => throw entry.key),
        );

        final result = await repository.classify('/leaf.jpg');

        expect(
          result,
          isA<Err<LeafPrediction>>().having(
            (r) => r.failure,
            'failure',
            entry.value,
          ),
        );
      });
    }

    test(
      'خطأ غير متوقع (مش AppException) بيتحول UnknownFailure ومبيترميش',
      () async {
        final repository = LeafScanRepositoryImpl(
          _FakeRemoteDataSource((_) async => throw StateError('bug')),
        );

        final result = await repository.classify('/leaf.jpg');

        expect(
          result,
          isA<Err<LeafPrediction>>().having(
            (r) => r.failure,
            'failure',
            isA<UnknownFailure>(),
          ),
        );
      },
    );
  });
}
