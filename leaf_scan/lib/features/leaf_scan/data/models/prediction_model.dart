// lib/features/leaf_scan/data/models/prediction_model.dart
import '../../../../core/errors/exceptions.dart';
import 'class_score_model.dart';

/// رد POST /predict:
/// { success, predicted_class, confidence, top_predictions, notice }
///
/// القيم زي ما السيرفر بيرجعها. الـ repository هو اللي بيحوّل أسماء الـ API
/// لـ ids داخلية والنسبة المئوية لـ 0..1.
class PredictionModel {
  const PredictionModel({
    required this.predictedClass,
    required this.confidencePercent,
    required this.topPredictions,
    this.notice,
  });

  /// اسم الفئة الأساسية زي ما المودل بيرجعه.
  final String predictedClass;

  /// نسبة مئوية من 0 إلى 100.
  final double confidencePercent;

  final List<ClassScoreModel> topPredictions;

  /// تنبيه نصي من السيرفر (إنجليزي). بنحتفظ بيه بس ومش بنعرضه.
  final String? notice;

  factory PredictionModel.fromJson(Map<String, dynamic> json) {
    if (json['success'] != true) {
      throw const InvalidResponseException('success is not true');
    }

    final top = json['top_predictions'];
    if (top is! List) {
      throw const InvalidResponseException(
        'top_predictions is missing or not a list',
      );
    }

    final notice = json['notice'];

    return PredictionModel(
      predictedClass: readRequiredString(
        json['predicted_class'],
        'predicted_class',
      ),
      confidencePercent: readPercent(json['confidence'], 'confidence'),
      topPredictions: top.map(ClassScoreModel.fromJson).toList(),
      notice: notice is String ? notice : null,
    );
  }
}
