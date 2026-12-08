// lib/features/leaf_scan/domain/repositories/leaf_scan_repository.dart
import '../../../../core/errors/result.dart';
import '../entities/leaf_prediction.dart';

/// عقد تحليل صور الورق. الـ domain بيعرف الواجهة دي بس، والتنفيذ
/// (الاتصال بالـ API) في طبقة الـ data.
abstract interface class LeafScanRepository {
  /// بيحلل الصورة اللي مسارها [imagePath] على الجهاز.
  ///
  /// بيرجّع [Ok] بالنتيجة، أو [Err] بسبب الفشل. مبيرميش exceptions.
  Future<Result<LeafPrediction>> classify(String imagePath);
}
