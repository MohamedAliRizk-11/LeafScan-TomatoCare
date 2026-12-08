// lib/features/leaf_scan/domain/entities/image_pick_result.dart
import '../../../../core/errors/failures.dart';

/// نتيجة محاولة الحصول على صورة (من المعرض أو بعد الالتقاط).
/// الإلغاء حالة منفصلة لأنه مش error.
sealed class ImagePickResult {
  const ImagePickResult();
}

final class ImagePicked extends ImagePickResult {
  const ImagePicked(this.path);

  final String path;
}

final class ImagePickCancelled extends ImagePickResult {
  const ImagePickCancelled();
}

final class ImagePickFailed extends ImagePickResult {
  const ImagePickFailed(this.failure);

  final Failure failure;
}
