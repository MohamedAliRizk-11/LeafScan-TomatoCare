// // import 'package:flutter/material.dart';

// // /// كل ألوان التطبيق في مكان واحد.
// // /// مفيش widget المفروض يكتب `Color(0x...)` مباشرة.
// // abstract final class AppColors {
// //   // من لستة الألوان بتاعتك
// //   static const Color primary = Color(0xFF1F5C3A); // الأخضر الغامق
// //   static const Color mint = Color(0xFFD5E9CE); // الأخضر الفاتح
// //   static const Color background = Color(0xFFF6F8F3); // خلفية الشاشات
// //   static const Color white = Color(0xFFFFFFFF);
// //   static const Color danger = Color(0xFFBB3827); // الأحمر (مرض)
// //   static const Color dangerSoft = Color(0xFFFDE7E7); // خلفية الأحمر الفاتح
// //   static const Color muted = Color(0xFF79867C); // النصوص الثانوية

// //   // تقديرية من التصميم (مش من لستتك) - عدّلها لو عندك الرقم الدقيق
// //   static const Color ink = Color(0xFF14291D); // العناوين
// //   static const Color border = Color(0xFFE4E9E2); // حدود الكروت
// // }

// // lib/app/theme/app_colors.dart
// import 'package:flutter/material.dart';

// /// كل ألوان التطبيق في مكان واحد.
// /// مفيش widget المفروض يكتب `Color(0x...)` مباشرة.
// abstract final class AppColors {
//   // من لستة الألوان بتاعتك
//   static const Color primary = Color(0xFF1F5C3A); // الأخضر الغامق
//   static const Color mint = Color(0xFFD5E9CE); // الأخضر الفاتح
//   static const Color background = Color(0xFFF6F8F3); // خلفية الشاشات
//   static const Color white = Color(0xFFFFFFFF);
//   static const Color danger = Color(0xFFBB3827); // الأحمر (مرض)
//   static const Color dangerSoft = Color(0xFFFDE7E7); // خلفية الأحمر الفاتح
//   static const Color muted = Color(0xFF79867C); // النصوص الثانوية

//   // تقديرية من التصميم (مش من لستتك) - عدّلها لو عندك الرقم الدقيق
//   static const Color ink = Color(0xFF14291D); // العناوين
//   static const Color border = Color(0xFFE4E9E2); // حدود الكروت
//   static const Color mintSoft = Color(0xFFE6F0E2); // دايرة أرقام الخطوات
//   static const Color onPrimarySoft = Color(0xCCFFFFFF); // أبيض 80% فوق الأخضر
// }
// lib/app/theme/app_colors.dart
import 'package:flutter/material.dart';

/// كل ألوان التطبيق في مكان واحد.
/// مفيش widget المفروض يكتب `Color(0x...)` مباشرة.
abstract final class AppColors {
  // من لستة الألوان بتاعتك
  static const Color primary = Color(0xFF1F5C3A); // الأخضر الغامق
  static const Color mint = Color(0xFFD5E9CE); // الأخضر الفاتح
  static const Color background = Color(0xFFF6F8F3); // خلفية الشاشات
  static const Color white = Color(0xFFFFFFFF);
  static const Color danger = Color(0xFFBB3827); // الأحمر (مرض)
  static const Color dangerSoft = Color(0xFFFDE7E7); // خلفية الأحمر الفاتح
  static const Color muted = Color(0xFF79867C); // النصوص الثانوية

  // تقديرية من التصميم (مش من لستتك) - عدّلها لو عندك الرقم الدقيق
  static const Color ink = Color(0xFF14291D); // العناوين
  static const Color border = Color(0xFFE4E9E2); // حدود الكروت
  static const Color mintSoft = Color(0xFFE6F0E2); // دايرة أرقام الخطوات
  static const Color onPrimarySoft = Color(0xCCFFFFFF); // أبيض 80% فوق الأخضر

  // شاشة الكاميرا (تقديرية من التصميم)
  static const Color cameraBackground = Color(0xFF0F1A14);
  static const Color cameraSurface = Color(0xFF1E2E25);
  static const Color cameraFrame = Color(0xFFA8D8B0);
}
