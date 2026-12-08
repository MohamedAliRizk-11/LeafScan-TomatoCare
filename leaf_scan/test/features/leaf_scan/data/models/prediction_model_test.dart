// test/features/leaf_scan/data/models/prediction_model_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/errors/exceptions.dart';
import 'package:leaf_scan/features/leaf_scan/data/models/class_score_model.dart';
import 'package:leaf_scan/features/leaf_scan/data/models/prediction_model.dart';

/// نفس شكل المثال في عقد الـ API.
const Map<String, dynamic> _json = {
  'success': true,
  'predicted_class': 'early_blight',
  'confidence': 100.0,
  'top_predictions': [
    {'class_name': 'early_blight', 'confidence': 100.0},
    {'class_name': 'late_blight', 'confidence': 0.0},
    {'class_name': 'tomato_mosaic_virus', 'confidence': 0.0},
  ],
  'notice':
      'AI prediction only. Confirm disease diagnosis with an agricultural '
      'specialist.',
};

void expectInvalid(Map<String, dynamic> json) {
  expect(
    () => PredictionModel.fromJson(json),
    throwsA(isA<InvalidResponseException>()),
  );
}

void main() {
  group('PredictionModel.fromJson (رد صالح)', () {
    test('بيقرا الحقول الأساسية', () {
      final model = PredictionModel.fromJson(_json);

      expect(model.predictedClass, 'early_blight');
      expect(model.confidencePercent, 100.0);
    });

    test('بيقرا top_predictions بنفس الترتيب والقيم', () {
      final model = PredictionModel.fromJson(_json);

      expect(model.topPredictions.map((s) => s.className), [
        'early_blight',
        'late_blight',
        'tomato_mosaic_virus',
      ]);
      expect(model.topPredictions.map((s) => s.confidencePercent), [
        100.0,
        0.0,
        0.0,
      ]);
    });

    test('بيحتفظ بالـ notice', () {
      expect(
        PredictionModel.fromJson(_json).notice,
        startsWith('AI prediction'),
      );
    });

    test('notice ناقصة أو مش نص: null من غير error', () {
      expect(
        PredictionModel.fromJson({..._json}..remove('notice')).notice,
        isNull,
      );
      expect(PredictionModel.fromJson({..._json, 'notice': 5}).notice, isNull);
    });

    test('الثقة كرقم صحيح (int) مقبولة', () {
      final model = PredictionModel.fromJson({..._json, 'confidence': 87});

      expect(model.confidencePercent, 87.0);
    });

    test('top_predictions فاضية مقبولة (مفيش بدائل)', () {
      final model = PredictionModel.fromJson({..._json, 'top_predictions': []});

      expect(model.topPredictions, isEmpty);
    });
  });

  group('PredictionModel.fromJson (ردود غير صالحة)', () {
    test('success = false', () {
      expectInvalid({..._json, 'success': false});
    });

    test('success ناقصة', () {
      expectInvalid({..._json}..remove('success'));
    });

    test('predicted_class ناقصة أو فاضية أو مش نص', () {
      expectInvalid({..._json}..remove('predicted_class'));
      expectInvalid({..._json, 'predicted_class': ''});
      expectInvalid({..._json, 'predicted_class': 3});
    });

    test('confidence ناقصة أو مش رقم', () {
      expectInvalid({..._json}..remove('confidence'));
      expectInvalid({..._json, 'confidence': 'high'});
    });

    test('confidence برا 0..100 أو NaN', () {
      expectInvalid({..._json, 'confidence': 100.5});
      expectInvalid({..._json, 'confidence': -1});
      expectInvalid({..._json, 'confidence': double.nan});
    });

    test('top_predictions ناقصة أو مش list', () {
      expectInvalid({..._json}..remove('top_predictions'));
      expectInvalid({..._json, 'top_predictions': 'x'});
    });

    test('عنصر في top_predictions مش object', () {
      expectInvalid({
        ..._json,
        'top_predictions': ['early_blight'],
      });
    });

    test('عنصر في top_predictions من غير class_name صالح', () {
      expectInvalid({
        ..._json,
        'top_predictions': [
          {'confidence': 10},
        ],
      });
      expectInvalid({
        ..._json,
        'top_predictions': [
          {'class_name': '', 'confidence': 10},
        ],
      });
    });

    test('عنصر في top_predictions بثقة غير صالحة', () {
      expectInvalid({
        ..._json,
        'top_predictions': [
          {'class_name': 'early_blight', 'confidence': 120},
        ],
      });
    });
  });

  group('ClassScoreModel.fromJson', () {
    test('بيقرا عنصر صالح', () {
      final model = ClassScoreModel.fromJson({
        'class_name': 'late_blight',
        'confidence': 8.2,
      });

      expect(model.className, 'late_blight');
      expect(model.confidencePercent, 8.2);
    });

    test('مش object بيرمي InvalidResponseException', () {
      expect(
        () => ClassScoreModel.fromJson(42),
        throwsA(isA<InvalidResponseException>()),
      );
    });
  });
}
