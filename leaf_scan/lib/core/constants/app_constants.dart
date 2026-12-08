// /// مسافات وأنصاف أقطار موحدة عشان الشكل يبقى متناسق.
// class AppSpacing {
//   AppSpacing._();
//   static const double xs = 4;
//   static const double sm = 8;
//   static const double md = 16;
//   static const double lg = 24;
//   static const double xl = 32;
// }

// class AppRadius {
//   AppRadius._();
//   static const double card = 24;
//   static const double button = 20;
//   static const double image = 28;
// }

// lib/core/constants/app_constants.dart

/// ثوابت عامة. القيم المعلّمة "مؤقت" لازم تتأكد مع فريق الـ ML.
abstract final class AppConstants {
  /// الصيغ المقبولة للصور (مؤقت)
  static const List<String> allowedImageExtensions = ['jpg', 'jpeg', 'png'];

  /// أقصى بُعد للصورة من المعرض بالبكسل (مؤقت)
  static const double maxImageDimension = 1600;

  /// جودة الضغط لصور المعرض (مؤقت)
  static const int imageQuality = 90;
}
