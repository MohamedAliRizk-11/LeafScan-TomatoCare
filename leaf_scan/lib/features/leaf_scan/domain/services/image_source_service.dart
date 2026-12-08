// lib/features/leaf_scan/domain/services/image_source_service.dart
import '../../../../core/errors/failures.dart';
import '../entities/image_pick_result.dart';

/// واجهة الحصول على الصور من الجهاز (مش من الـ API).
/// الـ domain بيعرف الواجهة بس، والتنفيذ في طبقة الـ data.
abstract interface class ImageSourceService {
  /// بيطلب إذن الكاميرا. بيرجع null لو متاح، أو Failure لو لأ.
  Future<Failure?> requestCameraPermission();

  /// بيفتح المعرض ويرجع الصورة بعد التحقق منها.
  Future<ImagePickResult> pickFromGallery();

  /// بيتحقق من ملف صورة (موجود؟ صيغة مدعومة؟ مش فاضي؟).
  Future<ImagePickResult> validateImage(String path);

  /// بيفتح إعدادات التطبيق (لما الإذن يترفض نهائياً).
  Future<void> openSettings();
}
