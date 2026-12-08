// test/features/leaf_scan/domain/entities/leaf_prediction_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/class_score.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';

void main() {
  group('ClassScore', () {
    test('نفس القيم = متساويين', () {
      expect(
        const ClassScore(classId: 'late_blight', confidence: 0.5),
        const ClassScore(classId: 'late_blight', confidence: 0.5),
      );
    });

    test('ثقة مختلفة = مش متساويين', () {
      expect(
        const ClassScore(classId: 'late_blight', confidence: 0.5),
        isNot(const ClassScore(classId: 'late_blight', confidence: 0.6)),
      );
    });

    test('نسبة مئوية بالغلط (87 بدل 0.87) بتتمسك', () {
      final percentByMistake = 87.0;
      expect(
        () => ClassScore(classId: 'late_blight', confidence: percentByMistake),
        throwsA(isA<AssertionError>()),
      );
    });

    test('ثقة سالبة أو NaN بتتمسك', () {
      final negative = -0.1;
      final notANumber = double.nan;
      expect(
        () => ClassScore(classId: 'late_blight', confidence: negative),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => ClassScore(classId: 'late_blight', confidence: notANumber),
        throwsA(isA<AssertionError>()),
      );
    });

    test('id فاضي بيتمسك', () {
      final emptyId = '';
      expect(
        () => ClassScore(classId: emptyId, confidence: 0.5),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('LeafPrediction', () {
    test('بيحتفظ بالبيانات والبدائل افتراضياً فاضية', () {
      const prediction = LeafPrediction(classId: 'healthy', confidence: 0.95);

      expect(prediction.classId, 'healthy');
      expect(prediction.confidence, 0.95);
      expect(prediction.alternatives, isEmpty);
    });

    test('المساواة بالقيمة بما فيها البدائل', () {
      const a = LeafPrediction(
        classId: 'late_blight',
        confidence: 0.87,
        alternatives: [ClassScore(classId: 'early_blight', confidence: 0.08)],
      );
      const b = LeafPrediction(
        classId: 'late_blight',
        confidence: 0.87,
        alternatives: [ClassScore(classId: 'early_blight', confidence: 0.08)],
      );

      expect(a, b);
    });

    test('ترتيب البدائل مهم', () {
      const a = LeafPrediction(
        classId: 'late_blight',
        confidence: 0.87,
        alternatives: [
          ClassScore(classId: 'early_blight', confidence: 0.08),
          ClassScore(classId: 'target_spot', confidence: 0.03),
        ],
      );
      const b = LeafPrediction(
        classId: 'late_blight',
        confidence: 0.87,
        alternatives: [
          ClassScore(classId: 'target_spot', confidence: 0.03),
          ClassScore(classId: 'early_blight', confidence: 0.08),
        ],
      );

      expect(a, isNot(b));
    });

    test('نسبة مئوية بالغلط في التصنيف الأساسي بتتمسك', () {
      final percentByMistake = 87.0;
      expect(
        () => LeafPrediction(
          classId: 'late_blight',
          confidence: percentByMistake,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
