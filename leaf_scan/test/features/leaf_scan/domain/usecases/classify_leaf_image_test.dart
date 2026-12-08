// test/features/leaf_scan/domain/usecases/classify_leaf_image_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:leaf_scan/core/errors/failures.dart';
import 'package:leaf_scan/core/errors/result.dart';
import 'package:leaf_scan/features/leaf_scan/domain/entities/leaf_prediction.dart';
import 'package:leaf_scan/features/leaf_scan/domain/repositories/leaf_scan_repository.dart';
import 'package:leaf_scan/features/leaf_scan/domain/usecases/classify_leaf_image.dart';

/// repository وهمي للاختبار بس: بيرجّع النتيجة اللي اديناهاله ويسجّل
/// المسارات اللي اتبعتتله.
class _FakeLeafScanRepository implements LeafScanRepository {
  _FakeLeafScanRepository(this._result);

  final Result<LeafPrediction> _result;
  final List<String> receivedPaths = [];

  @override
  Future<Result<LeafPrediction>> classify(String imagePath) async {
    receivedPaths.add(imagePath);
    return _result;
  }
}

void main() {
  const prediction = LeafPrediction(classId: 'healthy', confidence: 0.95);

  test('بيمرر المسار للـ repository ويرجّع النجاح زي ما هو', () async {
    const okResult = Ok<LeafPrediction>(prediction);
    final repository = _FakeLeafScanRepository(okResult);
    final useCase = ClassifyLeafImage(repository);

    final result = await useCase('/leaf.jpg');

    expect(result, same(okResult));
    expect(repository.receivedPaths, ['/leaf.jpg']);
  });

  test('بيرجّع الـ Failure زي ما هو من غير تغيير', () async {
    const errResult = Err<LeafPrediction>(UnknownFailure());
    final useCase = ClassifyLeafImage(_FakeLeafScanRepository(errResult));

    final result = await useCase('/leaf.jpg');

    expect(result, same(errResult));
  });

  test('بينادي الـ repository مرة واحدة لكل استدعاء', () async {
    final repository = _FakeLeafScanRepository(
      const Ok<LeafPrediction>(prediction),
    );
    final useCase = ClassifyLeafImage(repository);

    await useCase('/a.jpg');
    await useCase('/b.jpg');

    expect(repository.receivedPaths, ['/a.jpg', '/b.jpg']);
  });
}
