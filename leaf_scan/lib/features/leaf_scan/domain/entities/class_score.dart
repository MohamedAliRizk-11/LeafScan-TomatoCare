// lib/features/leaf_scan/domain/entities/class_score.dart
import 'package:equatable/equatable.dart';

/// تصنيف + درجة ثقته.
class ClassScore extends Equatable {
  const ClassScore({required this.classId, required this.confidence})
    : assert(classId != '', 'classId must not be empty'),
      assert(
        confidence >= 0 && confidence <= 1,
        'confidence must be a fraction between 0 and 1',
      );

  /// الـ id الداخلي للتصنيف (نفس LeafClassInfo.id مش اسم الـ API).
  final String classId;

  /// نسبة من 0.0 إلى 1.0 (مش من 0 لـ 100).
  final double confidence;

  @override
  List<Object?> get props => [classId, confidence];
}
