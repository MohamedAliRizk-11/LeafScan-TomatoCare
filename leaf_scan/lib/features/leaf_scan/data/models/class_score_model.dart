// lib/features/leaf_scan/data/models/class_score_model.dart
import '../../../../core/errors/exceptions.dart';

/// عنصر من top_predictions: { "class_name": "...", "confidence": 99.85 }.
/// القيم هنا زي ما السيرفر بيرجعها (اسم الـ API ونسبة مئوية 0..100).
/// التحويل للـ domain بيحصل في الـ repository.
class ClassScoreModel {
  const ClassScoreModel({
    required this.className,
    required this.confidencePercent,
  });

  /// اسم الفئة زي ما المودل بيرجعه (مش الـ id الداخلي).
  final String className;

  /// نسبة مئوية من 0 إلى 100.
  final double confidencePercent;

  factory ClassScoreModel.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const InvalidResponseException(
        'top_predictions item is not an object',
      );
    }
    return ClassScoreModel(
      className: readRequiredString(json['class_name'], 'class_name'),
      confidencePercent: readPercent(json['confidence'], 'confidence'),
    );
  }
}

/// نص مطلوب وغير فاضي، أو InvalidResponseException.
String readRequiredString(Object? value, String field) {
  if (value is! String || value.isEmpty) {
    throw InvalidResponseException('$field is missing or not a string');
  }
  return value;
}

/// نسبة مئوية (0 إلى 100) كـ double، أو InvalidResponseException.
double readPercent(Object? value, String field) {
  if (value is! num) {
    throw InvalidResponseException('$field is missing or not a number');
  }
  final percent = value.toDouble();
  if (percent.isNaN || percent < 0 || percent > 100) {
    throw InvalidResponseException('$field is out of the 0..100 range');
  }
  return percent;
}
