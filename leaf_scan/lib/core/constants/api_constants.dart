// lib/core/constants/api_constants.dart

/// إعدادات الـ API (مؤكدة من زميلك: POST /predict والحقل file).
abstract final class ApiConstants {
  /// بنغيّره وقت التشغيل من غير ما نعدل الكود:
  ///   flutter run --dart-define=API_BASE_URL=http://192.168.1.5:8000
  /// الافتراضي هو عنوان الكمبيوتر من جوه Android emulator.
  /// مهم: 127.0.0.1 جوه الـ emulator بيشاور على الـ emulator نفسه مش الكمبيوتر.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static const String predictPath = '/predict';

  /// اسم حقل الصورة في الـ multipart/form-data.
  static const String imageField = 'file';

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration sendTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);
}
