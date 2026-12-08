// lib/features/leaf_scan/domain/entities/leaf_prediction.dart
import 'package:equatable/equatable.dart';

import 'class_score.dart';

/// نتيجة تحليل صورة واحدة.
///
/// "أعلى 3 توقعات" = التصنيف الأساسي ([classId]) + [alternatives] (اتنين).
class LeafPrediction extends Equatable {
  const LeafPrediction({
    required this.classId,
    required this.confidence,
    this.alternatives = const [],
  }) : assert(classId != '', 'classId must not be empty'),
       assert(
         confidence >= 0 && confidence <= 1,
         'confidence must be a fraction between 0 and 1',
       );

  /// الـ id الداخلي للتصنيف الأساسي (نفس LeafClassInfo.id).
  /// الاسم العربي والصورة بيتجابوا من LeafClasses.byId.
  final String classId;

  /// ثقة المودل في التصنيف الأساسي: نسبة من 0.0 إلى 1.0.
  /// ده score من المودل مش احتمال مُعايَر، فمتتعرضش كتأكيد تشخيص.
  final double confidence;

  /// أقرب تصنيفات تانية بترتيب الثقة، من غير التصنيف الأساسي.
  /// (الـ repository هو اللي بيضمن إن الأساسي مش جواها.)
  final List<ClassScore> alternatives;

  @override
  List<Object?> get props => [classId, confidence, alternatives];
}
