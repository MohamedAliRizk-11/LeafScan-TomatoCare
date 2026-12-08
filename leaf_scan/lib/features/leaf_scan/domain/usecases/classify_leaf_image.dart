// lib/features/leaf_scan/domain/usecases/classify_leaf_image.dart
import '../../../../core/errors/result.dart';
import '../entities/leaf_prediction.dart';
import '../repositories/leaf_scan_repository.dart';

/// use case واحد: تحليل صورة ورقة.
///
/// بتتنادى كأنها دالة: `await classifyLeafImage('/path/leaf.jpg')`.
class ClassifyLeafImage {
  const ClassifyLeafImage(this._repository);

  final LeafScanRepository _repository;

  Future<Result<LeafPrediction>> call(String imagePath) =>
      _repository.classify(imagePath);
}
